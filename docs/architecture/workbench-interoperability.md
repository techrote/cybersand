---
title: Workbench interoperability for vehicles and destruction
status: Approved design
document-kind: contract
scope: Permanent requirements, current integration boundaries and staged acceptance of mixed Workbench sessions
canonical-for: [workbench-feature-interoperability]
last-reviewed: 2026-12-26
related-documents: [shared-workbench-authoring-data.md, cumulative-workbench-mechanics.md, rapier-owned-physics-sessions.md, ../decisions/ADR-007-rigid-body-cellular-coupling.md, ../decisions/ADR-008-bounded-approximate-fidelity.md, ../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# Workbench interoperability for vehicles and destruction

[Industry](../operations/industry.md) enrolls one runner in the same session. An optional subdocument configures the accepted equipment frame. The cellular worker services machine ports and stock under its existing exclusive World access. The main thread handles grip, payload impulses and presentation from copied observations. Installation footprints occupy Play independently of visual trim and foreground contact. An authoring change to a bound frame is staged against the editable baseline and ordered paint overlays before restart. Ordinary saves exclude live machine damage, stock transfers and hand targets.

[Deckwalker](../operations/deckwalker.md) adds an optional versioned start to the same Setup. The runner is an existing Acrobat instance. Its input and local traversal observations pass through the physical session. The mechanical owner accepts equipment requests at the joined material and body boundary. A nearby Cableworks pilot transfer changes the active lease and retains both poses. Course counts device work only from consecutive accepted steps. The editable start omits transient health, inventory spending and damage.

## From Maps to Test copy

**Current on this Windows branch, 26 December 2026.** Start the development
Workbench and open **Maps**. Windows admits the full panoramas here without
a launcher option. Older launch options still work. The Playbook uses the same
exemplar IDs, descriptions and replacement owner as Commands → Map. It also
indexes the tours, mixed yards and **My starts**. Saved names stay separate
from built-in IDs. A changed world requires a fresh choice before confirmation.

* **Starting ride** substitutes the first actor at load. **Scene → Place**
  adds an assembly while paused. In the cast, **Set** commits X, Y and
  degrees through placement validation. **Live grab** is a running interaction.
  Inspecting an idle copy leaves the pilot alone. **Pilot + start** in Scene
  or Drive pairs a persistent instance ID with the next Save and Test. Check
  Pilot and Start above the inspector. **Observer** releases input and
  **Hand back** returns live control to the previous producer. Both keep
  the authored starting pilot and its enabled human control. An explicit
  incompatible controller edit, removal or replacement clears that choice.
  A job can still request its own driver.
* The compact strip reports the applied Water solver. Put the Kettle On
  borrows Wave Flow. Switching directly to Meridian restores the prior
  applied policy and preserves pending Water Lab edits separately. Explicit
  Water Lab choices still supersede the loan. The main thread caches one
  private Kettle recipe and deep-copies it per opening. It never shares a
  live World. Reverse coverage removes only fully hidden Scripted rectangles
  after shading. Small Play strokes keep ordered overlays when compiling them
  into visible rectangles would grow the document. Native limits still apply.
* **Test copy** needs a paused, settled start. Wait for **Breakable · live**
  to include destruction. The copy inherits accepted Water construction
  settings, light, renderer and blast choices. **Cancel** in either loading
  window discards the attempt. The editor stays paused until the private
  copy closes. On Windows the Test window fits the editor monitor's usable
  area, including its frame. It opens without activation. Click inside the
  copy to give it keyboard focus. **Again** rebuilds the same copy. Explicit
  map replacement disqualifies the run on confirmed installation even
  when actors and jobs match. A refused preparation keeps credit.
  **Return · discard copy** resumes the parent with its original view.
  See [Breakable worlds](../operations/breakable-worlds.md#how-do-i-read-supports)
  for the overlay and two short courses.

### Which pilot survives an edit or a restart?

In `shared_workbench.gd::installed`, an acknowledged retained edit resolves
the **live instance ID** in the new session, in either roster view. Observer
stays released. Losing that actor leaves no pilot. A first cast on an empty
canvas can acquire one. An explicit pilot request wins, including the zero
in a saved Observer voyage. A new start clears the old controller returns.
Setup v2 prefers `start_pilot`, then the legacy selected Human when that
field is absent, then the first enabled Human if the legacy selection cannot
drive. Zero selection alone is not a voyage. `select_instance` separates
the IDs when an edit changes the legacy selection. Returning to that row
restores its single field. Deliberate starting choices stay explicit. Legacy courses
restore the first eligible stage driver and prior producers in either view.

On 27 December 2026, Windows x64, the pilot correction over `c0ed236f13`
with the Godot, Rapier and native library below passed the existing
headless Goal, Lockflight and Playbook round trip. Use Godot
`--headless --path godot -s res://tests/test_workbench_goal.gd`, then
`test_workbench_lockflight.gd -- --playbook` and
`test_workbench_playbook_roundtrip.gd -- --playbook --pilot-by-instance`
twice in a fresh profile, adding `--reopen` on the second run. These are
scripted checks without a load-time gate. At (405,85) Wisp #2 kept control
after placement. The former result was #1. Lockflight restored #3 after
four stages with both clocks at zero, paused, without a guide. Before the
fix, only the pilot differed in that final assertion. The live ballast
had also reached 2.0 before the fix, but Scout #2 lost control. Actor
composition's old return cache was already empty when #1 took #5's place.

The first correction at `10a55737d4` introduced one Wideworld difference
on reopening. Only `start_pilot` changed from absent to 1, because Save
alone had split the two IDs. At `9d5657f308` the existing headless
`test_workbench_wideworld.gd` passed all 82 checks on the same Windows
runtime, including exact equality after driving three actors, cutting
the hopper and reopening. The mixed-actor hand-back, Pilot UI, Tuning,
Goal, Scene Composer and Lockflight checks passed again.

A new course added after a placement must distinguish the automatically
split legacy field from an explicit Pilot + start choice. The Windows
headless `test_workbench_test_play.gd` at `9d5657f308` started boat #1
instead of Scout #2 and missed both gates. With the split field removed
from the staged course, Scout #2 cleared the crest at step 10 and
handed control to boat #1 at step 17. This projection leaves the editor
and any deliberately chosen starting ID intact.

### Windows authoring evidence

On 26 December 2026 the Windows Vulkan evaluator with the code in
`8468726808` opened My starts → two-scouts. In Scene, choose #1 with
Pilot + start, use Observer, reclaim #1, inspect #2 and Hand back.
The live label read passive while Start remained #1. Save start, Load,
enable Breakable and Test. Load, Test and Again all piloted #1 with #2
inspected. Return restored the paused tick 1 editor and the saved file
matched the Test digest. The existing headless Scene Composer check
uses the same sequence with copies #5 and #6 on Twin Scouts. It passed
28 checks, Instance Pilot 34, Test Play 50 and Actor Composition 202.
The latter used its native preparation refusal fixture with a Test run
marker to verify credit on refusal and invalidation on installation.


Branch `codex/one-workbench` started at `56d407aca6` (gameplay `20dcca94`).
Local Windows x64, Godot 4.7 stable `5b4e0cb0f`, Rapier 0.35.2,
native DLL SHA-256 `4f3611d2ffa586ca36d4602ba33f38b43bdd0d4195402330ff611bf975267e7e`.
The release player from Wideworld26 has SHA-256
`c42eb5d17f683eb8bcd52c19a9f36ebf811b1788623878d5276a7d9ffc09f95c`.
Use `--workbench --desk --lighting --independent-simulation` in the Vulkan
player. Local UI checks used window-targeted Windows input, 1600 × 900
and a 1280 × 720 Test. At the working delta recorded in `d49f770acc`,
Maps → Kettle → Paint on Play and Scripted → Save → My starts kept both
marks. Meridian showed PressureFlow. Chemical Works detached under the gas
sphere, reset to zero, detached again and returned at tick 1 with the same
view. At `f85e84cdb7` the two-Scout save ran Test as #2 while inspecting
#1. Changing to Skyjack withheld credit. `a892458b20` adds clearer labels
and aim marks. Foreground keyboard transfer and a full human Kettle run
remain unverified.

One timed headless sample each, Auto workers, native blit, same brush at
(300,520), milliseconds between calls and accepted publication in
`test_workbench_kettle_author.gd`. The baseline and branch used the
same map and brush. The branch also stages two workers over PressureFlow.

| Windows source | Open | Stroke | Undo | Saved reopen | Play rows after stroke |
| --- | ---: | ---: | ---: | ---: | ---: |
| 56d407aca6 | 11204 | 1549 | 1455 | 4702 | 15666 |
| d49f770acc worktree | 11205 | 1514 | 1349 | 5339 | 11114 |

Both start and undo at 11103 rows. These runs establish no latency win for
cold open or saved reopen. A separate full-plane comparison of ordered
material writes before and after culling matched all 8388608 Scripted
pixels (31531 to 27690 rectangles). A recipe-only call took 7502 ms cold
and 22 ms warm with a fresh policy and isolated edits. This excludes World
construction and presentation. No change to native stepping or area policy.

On 26 December 2026 the Windows release player with source `9bc4e156da`
opened Chemical Works via `--workbench --lighting --independent-simulation
--desk --map=chemworks --breakable` at 1600 × 900, Vulkan Forward+, blit,
Auto workers. From the Test mouse release to the first completed Windows
client capture with the live Breakable badge and Blast bar took 8.71 s
on first Test in a clean editor profile and 8.80 s on repeat. Two earlier
captures at `13fb212544` took 10.46 and 10.70 s. These are individual
observations with capture overhead and a 65 s timeout. Each guest had
its own new profile. The editor observed the ready receipt at 8.51 and
8.59 s. Most startup time remains in engine, script and world loading.
The helper no longer loads the authoring dependency graph.

Both decorated Test windows stayed inside the editor screen's work area
without foreground activation. Other DPI and monitor arrangements remain
unverified. At radius 14, blast under the left gas sphere across y 572 at
x 372, 385, 399, 411 and 421 in the 1280 × 720 copy. Each pass showed
4 loose and 53 broken. Again restored 0 and 0 with light and Breakable
live. Return preserved tick 1, view, pilot and the staged start SHA-256
`ca25e8572c546543f34ee9e00b085fc06254189a297fc58308bcb0b71083f272`.
Both Cancel controls were exercised. A full Kettle Test showed Wave Flow
and reached the ready receipt in 11.73 s. This checked startup only.

The existing Test Play fixture passed 50 checks each headless and with
`--visible-return-test` on Windows Vulkan. The Vulkan workspace audit
passed 361 checks including Compact at 150% text.

Reproduce from the project with Godot 4.7, isolated profile per process,
240 s local timeout, `--headless --path godot --script res://tests/test_workbench_NAME.gd -- --pilot-by-instance`.
Use `scene_composer`, `breakable_switch`, `kettle_author` and `test_play`.
For `playbook` use `--workbench --desk --compose --playbook` after the
separator on Windows. At `a892458b20` Playbook passed 101 checks, Scene 24 and Breakable 68,
including both courses. The scripted movement fixture supplies focus.
The desktop evaluator and local timings do not establish Web or Linux parity.

## 1. Permanent contract

**Approved.** PixelBoats, PixelTanks, PixelFlyers and ObjectShard name capabilities
of one editable CyberSand pixel World. A player must be able to build a ship,
drive a tracked machine aboard, land an aircraft, fracture the deck and flood
the hull using the same Workbench. That is a target acceptance scenario.
The [repository instructions](../../AGENTS.md) apply from the first prototype.

Every playable path must exercise native material state and the normal renderer.
The World owns pixels, reactions, Water and terrain. Rigid bodies have distinct
ownership and project occupancy through the engine interface. Use one coordinated
physics step for interacting bodies. The desktop owner keeps live Rapier objects
on the main thread. Workers receive values. Godot presents immutable snapshots
through the ordinary palette, World shaders and actor composition. Auxiliary
effects, bounded approximations and optional assists can enhance play while
respecting these boundaries. A drawn wave cannot substitute for Water contact.

The opening sections record the baseline and the ordered design. For local
Windows behavior, use the implementation checkpoints below, including Wideworld
and [Lockflight](#lockflight-and-playbook). No phase 11 was specified. Published platform binaries
have separate admission and provenance requirements.

## 2. Source audit

**Current at 7f34f8d926275ec1faac59af2bec31ccf77c2829.** Follow these paths
under `godot/scripts/`. A launcher tile alone says nothing about compatibility.

| Category | Reusable implementation | Remaining boundary |
| --- | --- | --- |
| PixelBoats | `pixelboats_scenes.gd` builds ordinary material recipes and vessel spawns. `pixelboats_panel.gd` applies them through Shared Workbench and queues native Water controls. | Scene loading replaces an authored start. Use Place to add to the current scene. Water policy applies to the World. |
| PixelFlyers | `workbench_actor_catalog.gd` registers aircraft and boats. `physical_actor_session.gd` installs the rigs. `pixelflyers/workbench_flight.gd` binds shared weather. | Flight environments replace starts. The baseline selects Flight view even on reopening a mixed inlet, intercepting ordinary paint. |
| PixelTanks | `pixeltanks_vehicle.gd` supplies bodies, sampled tracks, drive and contact. `pixeltanks_physics_bridge.gd` derives from the Workbench bridge. | `pixeltanks_runtime.gd` creates a separate native World, physics space, terrain loop and roster. Its .pxt session format is separate. Track Runs and Traction Contrails remain specialist fixtures. |
| ObjectShard | `workbench_mechanical_controller.gd` leases the installed World for Structures, sharing brushes and publication. | `simulation_worker.gd` refuses incompatible occupants and drivers. Structures suspends the ordinary bridge and owns a separate space. The M5 gallery has its own World. Live custody is outside authored-start saves. |

## 3. Shared lifetime and step ownership

**Approved.** Preserve the Workbench prepared transaction for placement. Bound
the number of bodies, parts, projections and edits before replacing a session.
An accepted retained edit may deliberately rebuild actor membership while
keeping cells. Normal pilot handoff, camera, tools and HUD must leave the active
World and physical session intact. Release input at handoff. Keep one advancing
owner, one presentation clock and the existing pause, failure and teardown fences.

The first Structures gate starts with a passive actor and a coherent body. The native
`godot/native_extension/mechanical_native_interval.inc` segment commit accepts
coherent poses and a Workbench sample. `object_shard_owned_session.gd` originally
sent an empty sample while reconciling material members. Extend registration and
observation together. Prove disjoint IDs, contact, force response, material
custody, pause and teardown before replacing the exclusive lease. Resolve the
M5 and Structures gravity assumptions explicitly. Never delete a refusal to
make a fixture appear to load.

### Phase 3 closure criteria • 20 December 2026

Local integration base `d82290476d58` descends from `b4b230d48a7e` via
`32318f3e84f1`. It adds only evidence to that Windows player. Shared
Structures remains opt-in. Signal Reach keeps its existing explicit switch.
The ordinary threaded owner and exclusive main-thread lease are alternatives.
A physics callback, command, provisional substep or completed native call
alone cannot acknowledge a public turn.

| Obligation | Observable desktop acceptance |
| --- | --- |
| Ordinary lifetime | Session lifetime, pause-transfer and Step suites. Check unique World, space, IDs, input release and one new accepted turn on Step. Inject an incomplete physics callback. It must pause without consuming further turns and expose recovery. |
| Shared Structures | Existing dry, wet, overload, exit, retirement and lease tests. Check disjoint actor and material owners, contact impulse, conserved cells, four solver segments to one accepted tick and no second stepper. A refused final response must leave the last accepted frontier and presentation credit intact, then allow replacement. |
| Publication | Failed World, tick, recovery, image ring and material completion cases. A failure during copy or late acknowledgement must never supply success or a new healthy visible snapshot. |
| Replacement | Exercise retained placement, cancel and stale completion across a new generation. Compare live roster, terrain, inputs and visible receipt before and after. Verify restart and disposal. |
| Persistence | Save an authored mixed start, reopen in another process, verify actors and cells and drive again. Retain separate GEN006 ownership and time-debt rules. |
| Regression | Run the integrated interoperability and failure suites against identified inputs. Render interactive paths, compare all 180 Signal Reach samples to Studio20b Whole, jump and freeze/resume. Record actual native and display rates separately. |

These are experimental desktop gates. A supported refusal must preserve
custody and a route back to play. Raw Rapier or native motion past a failed
frontier must be disclosed and quarantined. No rollback, runtime publication,
automatic default promotion or live simulation save is implied.

### Accepted turns and recovery

**Experimental desktop contract.** An ordinary Workbench has one native
worker. Main adopts a prepared roster on its matching installation receipt,
then owns actor control, Rapier stepping and presentation. Pilot and camera
changes do not transfer World ownership. Selecting Share actor space in
Structures explicitly joins that worker. The material owner then steps the
same physical space and the same native World exclusively on Main. Turning
Structures off rebuilds the authored start. No thread retains a scene node.

* On ordinary Step, a missing physical completion, failed actor completion
  or refused frame cancels the outstanding request. A physical count can
  advance alone. A subsequent frame, retry or command cannot supply the
  missing acknowledgement. An equipment generation refusal allows explicit
  actor Reset of the unchanged start. Other interrupted turns require a
  fresh start. A real native failure copies the last healthy presentation
  and reports the attempted tick separately.
* A shared turn consists of four solver segments, a completed native interval,
  verified response, final native health read and whole actor batch. Only
  then publish the material snapshot, Step serial and credits. A stale peer
  prevents delivery to the whole batch. Ordinary independent response
  freshness rules remain unchanged. A held lease cannot pump a status tick
  past the fault. The old published terrain stays visible. Unverified poses
  can disappear, and live gauges cannot award travel while held. PAINT
  also refuses native Copy, Fill and history requests from a retained
  selection, even when a shortcut bypasses the canvas. The joined owner
  refuses new native capture work after a publication fault. Restore
  rebuilds a working clipboard source.
* End mechanics revokes input and suspends the pilot before the confirmation.
  Cancel leaves the same lease paused. Release the controls before resuming.
  Confirm to retire the old graph. A retirement requested inside contact
  retains the space, graph and native owner until the callback returns.
* An overtaken Workbench transaction enters HELD before either serial clock
  consumes the foreign generation. The last accepted document remains
  available for Restore start or Load. The one exception is a Water Lab Apply
  or exit that this Main requested: its own ticket passes the fence.
* **Continue anyway** appears beside the status line whenever Workbench is
  held. It keeps the cells and rebuilds every actor at its current pose
  through the ordinary retained edit. For an unknown newer World it first
  takes the World the worker is running, if that is a Workbench canvas of the
  same size. The document and saved start are unchanged, so Save still writes
  the authored start.
* **Recover automatically** does the same without asking after a refused actor
  turn, at most three times in 30 seconds. It is on by default, kept in
  `user://workbench-holds.cfg`, and off with `--strict-holds`. Test scripts
  always start strict so a recovery cannot hide a fault. An unknown World
  always asks. A stopped native World and a Structures lease have no override;
  use Restore start. `test_workbench_hold_override.gd` covers these routes.
* Refusing an uncommitted preparation
  instead keeps the installed owner usable. GEN006 supplies its own operation
  proof and separate Worlds. Wideworld keeps one continuous World.

Run `tools/ci/run_workbench_interoperability.py --graphical --cases phase3`
with the prepared executable, project, source and fresh evidence directory.
The `ownership` subset covers both ordinary Step owners, held pilot input,
overtaken installation and late shared refusal. The graphical retirement
case yields a frame between direct callbacks while disabling only the
fixture's second caller. One hundred and eighty callbacks in a single draw
frame cannot exercise retirement under the two-turn responsive-play limit.
The two interactive fault options exist on test scripts only. They leave
the ordinary Workbench open for manual recovery.

## 4. Reusable actor capabilities

**Current local desktop candidate.** The existing catalogue and physical
session cover the [tracked fleet](#reusable-tracked-fleet--windows-20-december-2026).
The sampled chassis on painted solid ground uses `pixeltank_scout`. The
saved ID `scout` names a different rig. Virtual sections use worker-owned
terrain samples. The catalogue checks the same 16-section limit as the
bridge before replacing a World. Centipede consumes two, a virtual Scout
consumes one and the sampled Scout consumes none. The first-four slot limit
on bucket and blade owners still applies. Attachments add no drive sections.

| Identity | Owner and lifetime | Example in Bucket exchange |
|---|---|---|
| Model | Catalogue recipe shared by peers | `pixeltank_excavator_virtual` |
| Authored instance | Document, survives reorder and supported reopen | #7 |
| Live slot | Current physical session, resolved from installed ID | 1 |
| Body | Rig part and Rapier RID, valid only in that live space | tool part 3 |
| Bucket | Current native material owner, matched to request and generation | 2 |

The existing rig runs on the shared clock. A new pilot cannot spend a peer's
cargo. Accepted native collection and release receipts drive the corresponding
mass update. A refused request transfers nothing. This does not establish
unlimited drive sections or general granular load transfer.

### Pilot by instance

**Experimental desktop, 21 December 2026.** Toggle **By instance** beside
Pilot in **Actors & sources**. It changes the list without taking control,
spawning a rig or rebuilding the World. The normal Workbench now starts by instance. The standalone boat
and flight entries retain the model picker. For a prepared pair use `-- --mixed-yard=twins --pilot-by-instance`.
Gold marks the keyboard owner. An idle label denotes an unpiloted human
controller. The ring marks inspection.

To build the same pair from scratch, start with
`-- --mixed-yard=quay --pilot-by-instance`. In Actors & sources, Pilot
lists Observer and only installed actors that support human control.
Each row begins with the authored instance ID. Hover to see the model ID.
To add a second Scout while paused, open Configuration… → Actors,
inspect #2 and set Spawn X to 598 and Y to 192. Choose Duplicate at X/Y.
Close Configuration. Select #4 in Pilot. Play, hold D, then switch to #2.
Release and press D again. Inspecting a peer does not switch pilots.
Selecting Observer releases player input. Use the normal Place path to
add another model.

The existing control lease performs the handoff. The dropdown carries
neither live bodies nor an independent tick. It closes on installation
and rebinds choices from the admitted document. If a Step is pending,
the selection reverts to the actual pilot. Identical models can have
different owners. A removed actor's row number can be reused. The
authored actor ID, resolved to the current session slot, takes
precedence. No saved schema or model ID changes. Omit the launch flag
to keep the original catalogue, including model-based creation.

In this mode a retained edit preserves Observer. Removing the pilot releases
input. Explicit Observer on a voyage is honoured in either list. Releasing
input differs from Hand back, which restores the acknowledged prior controller
including stopped decisions. Explicit controller edits replace that return
target. Switching away during a timed boating experiment ends its schedule
and freezes its graph. Use Clear measurement history or run a new experiment
to resume logging. While playing as Wisp, inspect it before B or G. They cannot leak into Burst
or Drain during flight. Paused editing retains the original shortcuts.

For two excavators use `-- --mixed-yard=buckets --pilot-by-instance`. Play,
let the machines land, then tap H and G on #7. Once braced, briefly hold
I+L+O, then M. Lift with K+J+Y. Switch to #1, hold N, select #7 and release.
Press N again to deposit. Strokes depend on timing and the contents of
the bucket. Restore start for another try. Both examples are plain starts
available via Commands. With the catalogue selected, turn on By instance
to choose the second vehicle.

Run the graphical phase4 group with `tools/ci/run_workbench_interoperability.py`.
It includes both picker modes, the Lab handoff, Bucket exchange and the
catalogue capacity control. For the focused selector test run
`res://tests/test_workbench_instance_pilot.gd` with and without
`-- --pilot-by-instance` on the prepared desktop player. This check covers
duplicate creation, refused handoff, actual independent drive, identity
during handoff, sparse IDs after removal and the off control. The test
inherits headless focus from the lifetime harness.

## 5. Workbench authoring
### Scene composition and cast kits

**Current on the experimental Windows player, 21 December 2026.**
Open Compose or choose Studio → Scene (launch flag `--compose`). Paint returns
to the same map. At narrow widths switch between Library and Cast. Search the
catalogue for a model, capability or control. Double-click or use Place while
paused. Pick a grid size, Q/E for 15°, Shift for 1°, left-click to submit, Esc
or right-click to cancel. Mint means clear of the sampled footprints. The
ordinary owner still validates placement. Red shows a conflict with a saved
spawn, a current assembly or the extent. Duplicate keeps the original angle.
No actor becomes a cell stencil.

Inspect and Pilot are independent. Arrange moves a paused assembly. Live grab
is temporary during play. M and I are mass and inertia multipliers. A star
means unapplied. Apply before changing selection. Profile-driven aircraft use
their own settings. Edit actor opens the full equipment, controller, capacity
and tuning inspector. The applied settings and material history travel with
Save start. Test play launches a disposable desktop copy while the editor stays
paused. Close it to return. Deposit bucket cargo and finish Structures first.

Under Kits, select 1–16 members from the authored start, choose an anchor,
name the kit and save. Switch maps using Scene → Open a practice map. Place
together submits one retained change with fresh consecutive IDs, the anchor
first. The gold shape in the preview is the anchor. Relative spawn offsets,
controllers, equipment, tuning and internal peer relationships travel together.
External peer references, incompatible assemblies, an exhausted destination
budget and overlapping spawns are refused. Arrange the original spawns first.
The kit excludes terrain, objectives and transient motion. These presets stay
in the current profile under `user://workbench-kits`, up to 256 names and 1 MiB
per entry. Use a fresh name each time. The cast remains part of ordinary saves
even without the kit folder.

The Scene view submits existing Workbench actions. Saved and live assembly
rectangles are captured once while paused and rechecked at commit. Invalidation
tracks the physical epoch, World generation and accepted tick. A fresh document
retires inspector drafts, including IDs reused for another actor. Queued
flight tuning and vessel panels bind to a specific target. Generated, layered
and flattened readers share Setup numeric canonicalisation after validation.
The World, Rapier, tick ownership and file formats for levels are unchanged.

Run the desktop interoperability runner with `--graphical --cases phase5 test-play`.
The same-profile author-pair cases use separate processes. The scene-composer
case places, tunes and pilots a crawler, duplicates and removes a peer, stamps
the original pair on Transfer Quay, then returns to Paint. Start-format coverage
is in `res://tests/test_workbench_start_formats.gd`. These checks exercise
desktop authoring. Browser and arbitrary live-state restoration remain outside
this result.
**Rendered Windows receipt, 21 December.** Local source 198d33357dc4,
Phase 3 private runtime as pinned below, Godot 4.7 Compatibility on TITAN RTX.
Phase5-198d33357dc4.zip SHA-256
bbc5e79cdd0da1961f9331c1ec1c03bad1d88d5648e133aaf14b567dac9255fb.
All 4,251 extracted files verified. The six rendered cases author-pair,
author-pair-reopen, tuning-targets, scene-composer, studio and test-play passed
202 checks under the interoperability runner (360 seconds per process).
A separate launch confirmed selecting Scout #4 kept #2 piloted. Earlier attempts
caught an overlap at #2 and an invalid LineEdit method even on a zero exit.
Both were addressed before packaging. This local player does not change the
outstanding production provenance mismatch on Windows and Linux.




**Remaining scope across all categories.** Place, inspect, tune, duplicate, remove,
possess, release, edit terrain, save and reopen through ordinary controls.
Keep the existing [authored start semantics](shared-workbench-authoring-data.md).
Preserve actor options, spawn, edits and supported environmental configuration.
Validate IDs, schema and budgets before publishing. An unsupported reconstruction
must explain the conflict and preserve the prior document. A full live snapshot
requires a distinct contract.

## 6. Physical interactions
### Lockflight and Playbook

**Experimental Windows candidate, 21 December 2026.** Desk → Playbook · Maps
or Ctrl+K → Playbook browses practice maps, connected jobs and the large
canvas. Search by map, tool or actor. The cards are illustrations. Loading
uses the existing replacement confirmation and the current document owner.
Pause before loading. Leave an active Structures lease via Restore start.
Use --playbook for startup. Windows includes Meridian by default.
A rebuilt Main skips the welcome window. On a piloted instance course,
Restore start returns control to the first named driver if it is human
and enabled. This initial selection travels in the replacement setup.
Previously the last inspector selection could become the starting pilot
and the welcome dialog reopened when leaving Structures. The lockflight
test now leaves the ferry selected and checks the recovered start.

Launch with --mixed-yard=lockflight --pilot-by-instance --compose --drive --desk.
In Drive choose Share Structures, then P. Once Wisp lands and the helm
changes, pause with P. Pick shard on the wooden reservoir floor at 232,212.
The red cells preview the current automatic cut. Split requests the cut,
which may still be refused or deferred. Use P and watch the harbour rise.
Press W to carry Wisp until the course pauses. Release W. Switch to #1,
play and use D to drive into Water. At the next pause, switch to #3, play
and use W to lift off. Let keys go after handoff before issuing new input.
Try leaving the sill intact. Progress measures boarding, carriage and two
entries. The spill is a player choice. It does not award a stage.

The map uses an editable single Play plane, normal Wave Flow and the same
lease as Timber spillway. The boat deck is rigid. The timber opens a flood
path into the same harbour. This does not demonstrate a fracturing vessel.
Launch and splashdown zones test position. The rendered regression also
checks actual wet area. Save an authored start before enabling Structures.

The Load Paths observer reads each shared Rapier segment while its owner
is current. It retains the strongest reported upward point per actor pair
for this interval only. It records end poses and updates the bearing history
after successful publication. The 2,048-report scan budget covers the whole
turn. Existing strut sampling stays once per turn. Saturation can hide
contacts. This measurement does not apply forces or sum contact manifolds.
The ordinary unsegmented observer and course thresholds are unchanged.

Use tools/ci/run_workbench_interoperability.py with --graphical --cases
lock-gates on a prepared desktop player. Playbook checks browsing, cancelling
and normal map admission. Lockflight and its intact comparison record the
same crew, Water ledger, cut plan, handoffs and four physical legs. On the
5600X and TITAN RTX, earlier development runs with just the final segment
saw Wisp support on one turn out of 242 with upward reactions. A first
decorated spillway also filled the rigid slots with detached trim. Continuous
supports restored the free slot. On the revised map both runs finished and
retained all 10,465,965 Water units. Separate player hashes and rerun evidence
belong to the local assessment folder. No release runtime is updated.

#### Reopen a course in Playbook

**Local Windows experiment, 21 December 2026, Wideworld-Studio21.**
Playbook → My starts searches the current profile by saved name. Toggle it
again to return to the map catalogue. Pause, select a start, then confirm
replacement. Cancelling returns to the list. Only filenames are indexed.
The ordinary Load owner handles format checks, generator prompts and layer
adoption. A saved start contains authored edits. Simulation progress,
pilot motion and survey scores are transient. A gate cut in the editor
is itself an edit. Reopen the uncut file to repeat that experiment.

In Studio → Course, Apply or Revert the pending step before Save or Test play.
Leaving the rail preserves the form. Escape cancels a drag. Ordinary Load,
Restore and Playbook replacement also check for an unfinished step. Failed
World recovery retains priority. The guard covers this course form, not
a global undo history or every map-replacement command.

On instance-piloted courses Save, Restore and Test play serialize the
authored controls. A borrowed ferry returns to its prior controller.
An explicit controller edit supersedes the loan. Saving leaves the current
trip running under the same pilot. Structures recovery carries the chosen
save name into the new Main. This is an edit-time copy of the recipe and
does not transfer live Rapier objects or tick state. Ordinary non-course
selection, simulation scope, scheduling and physics defaults are unchanged.

Windows regression routes under godot/tests use isolated profiles and
--pilot-by-instance. Run test_workbench_course_return.gd for the boarded
Relay and test_workbench_course_draft.gd for Dispatch cancellation. With
--desk --compose --drive --panorama --playbook, run
test_workbench_playbook_roundtrip.gd twice in one new profile, adding
--reopen on the second launch. It edits the Air Mail delivery zone, paints
Sand above Water, checks guest isolation, drives both owners and compares
a 72 × 244 native material-ID column. test_workbench_meridian_start.gd
reopens a layered 8192 × 512 panorama through the same list and runs the
Prism gate again in Whole. Material-ID comparisons do not measure liquid
mass. Windows Main logs, source pin and acceptance notes are under
Wideworld-Studio21 in the local CyberSand-Assessments folder.

#### Comparing pace on the Windows evaluator

**Experimental, 21 December 2026.** Direct mixed-yard launches accept
`--yard-workers=1`, `2`, `4` or `6` for the initial native pool. These are
the existing Structures choices. Launchers 01b and 01c request four and
six workers for Lockflight. The unadorned Playbook and 01 retain the
prior settings. Loading a saved start or restoring an accepted setup
keeps its own settings. The last course action refreshes the stage button,
Desk and inspector in the same turn. Meridian can wrap both directions and
survey text with Studio rails visible.

The Structures pacing candidate keeps all four Rapier segments. Its owner
calls `object_shard_sync_snapshot` for population synchronization. The
private frozen grid can be reused only for the same session and incarnation
with identical ordered receipts, origins and rectangles. Replacing the grid
leaves held views intact. A completed installation reuses the grid preflight
but reads back every live collider again. Full evidence and pending transfers
still get separate editable copies. Older extensions take the detached path.

During native composition the coordinator advances through sorted actor cells
in the same order as the shard mask. Within a single mask operation a repeated
interior wake on the same block row is redundant. Preserve right-edge and
chunk wakes, individual IDs, column bounds and botanical invalidations.
Pressure and discovery still receive every cell. The existing worker pool
handles the cellular tick. By default the lease remains synchronous.

### Independent Workbench presentation

On Windows, the local 21 December 2026 evaluator adds these opt-ins.
Use 01f for Lockflight, 13b for Harbour Relay, 19b for Meridian Whole and
02b for its separately scoped Tight comparison. Keep blit and VSync.
See `CyberSand-Assessments/Independent21` for build inputs, release
player binding, raw route counters and controls. Measure native accepted
turns, manual Rapier steps and completed draws separately.

- `--independent-simulation` includes the dedicated Structures worker below.
  After acquisition the native owner can validate the pose frontier without
  exporting each intermediate receipt to script. Live Rapier stays on Main.
  When eligible, bounded copied hull samples travel with the exclusive
  World loan. Hydromechanics runs there after material service. Only the
  matching completion can return samples for the next turn. Ineligible
  service retains the synchronous path.
- Ordinary desktop actors use the existing cellular worker. One missed
  callback may be serviced from its exact completed sample. Recheck the
  lease, command and time, discard cancelled or expired work and never
  create a second simulation clock. See `test_workbench_independent_handoff.gd`.
- `--segment-worker` alongside the above moves native motion acceptance
  onto the dedicated worker. Join before the next dependent segment.
  This is a timing diagnostic. The 21 December Lockflight pilot spent
  roughly as long joining as computing. Run `test_structures_worker.gd`
  for all three modes. See `tools/isolated_rapier/README.md` for a
  separate headless process experiment with one private World. Its
  command and pose packets have no live Workbench transport.
- 01g adds `--presentation-interpolate`. Find “Toggle actor interpolation”
  in Workbench to change it. Blend only between two completed actor poses,
  with bounded visual delay. Pause, discontinuities and manipulation
  suppress blending. Camera follow and picking use displayed poses.
  Contact, control and material state remain authoritative.
  Exercise `test_workbench_actor_interpolation.gd` and
  `test_workbench_interpolated_motion.gd -- --pilot-by-instance`.

### Dedicated Structures worker

The collapse settings (Breakable worlds, Collapse Theatre) use this path on Windows without a flag.
While a turn there costs over 7 ms, the next frame waits for it instead of drawing the last one again.
Everywhere else it stays opt-in:

The Windows Workbench experiment `--structures-async` adds one dedicated
thread per eligible mixed Structures World. Launch 01e for Lockflight with
six native pool workers plus this thread. Compare 01d using the same Godot
release template and six workers on the synchronous path. Leave VSync,
Whole, four Rapier segments and blit unchanged. Timing and raw evidence are
in `CyberSand-Assessments/Lockflight-Draw21b`. This is local evaluation only.

The main owner advances live Rapier, authenticates all four segments and
prepares flooding before lending both native objects to a single slot.
The worker runs the World tick and the coordinator's post-tick material,
terrain and geometry service. It never calls Godot. Neither an occupied slot
nor a stale lease can issue a second tick. Rendering can consume the last
completed body geometry and poses during that loan. This can add one frame
of latency. Poll after draw and before new admission. A late result defers
new admission and counts the busy callback in Structures diagnostics.
Collection can also queue a Course action. While it awaits deferred delivery,
the worker path admits no further interval on the departing pilot's controls.
The Lockflight regression checks exact receipt and stop ticks at all three
automatic pauses. The initial worker build advanced one extra interval at
each pause in both six-worker runs on 21 December (Lockflight-Draw21).
There is no queue of speculative steps. Only collection on the same lease
can commit the result and publish the response. Pause drains before input
suspension and retirement returns the loan before releasing resources.
Worker failure holds the interval. Single-step, initial acquisition, active
M5 debris or microfragments and non-Windows builds retain synchronous service.

Run `test_structures_worker.gd` on Windows for duplicate, stale and replacement
refusals plus synchronous pose, revision and material parity. The paced
Lockflight replay records actor visibility and any draw with provisional
pose data. Draw counters measure engine callbacks, not monitor scanout.

Exercise `test_object_shard_m5_sync_snapshot.gd` for edit and live collider
invalidation. Run `make cumulative-mechanical-test` for moving masks,
including the literal per-cell comparison across activity boundaries.
The local Windows comparison and identities live in
`CyberSand-Assessments/Structures-Pace21`. Production runtime publication
remains separate.

Compare **Whole** before choosing a smaller area. Structures requires Whole.
Buffered tiles affect which materials can advance. They do not change the
size of the render texture. Meridian's basin option keeps Signal Reach live
while a remote spill may pause. A smaller render staging pool changes how
often GPU upload resources are reused and leaves the view unchanged.
Large Workbench blit publications retain exact current and previous CPU
images. When the old image has a single owner, the previous validated patch
rectangles can bring it up to date before the next patch. Replacement,
retained readers and rejected packets take the conservative copy path.

For rendered tests run `test_workbench_paced_lock.gd`,
`test_workbench_paced_relay.gd` and `test_workbench_paced_meridian.gd`
under `godot/tests` on desktop Compatibility with blit and a writable
`CYBERSAND_PACE_FILE`. Use the same pilot, Desk, Drive and panorama flags
as the corresponding interoperability fixtures. In Relay use `--miss`
to omit the latch and `--quiet` for ten seconds of idle play. For Meridian
use `--signal-tight` and compare Whole with `--region`. The supplementary
`test_workbench_paced_entry.gd` compares Scout with `--amphibian` in the
same harbour under gravity, with optional `--share` for both.

The observer samples accepted intervals and Rapier segments for Structures
and the published native ticks and manual bridge steps elsewhere. Count
wall time across actual play windows only. Draw counts and process callback
gaps cannot establish monitor presentation. A deficit against the target
clock does not count queued work. The private evaluator and its local
receipts do not close the separate production provenance gap.


### Drive and load transfer

**Experimental desktop candidate, 21 December 2026.** In Studio choose
Drive, or run the Workbench with --drive --pilot-by-instance. Open practice
maps from Scene or Commands. Pan on the chart, use the wheel there to zoom,
and try Follow pilot. Drive uses the normal cast, controls and actor session.
The chart samples the published texture with the material catalogue and up
to 96 registered actor markers plus the pilot and inspection target. It
never reads back the grid or starts a second simulation.

In Tideworks, D drives Scout #2 from the west pier. Latch H about ten cells
before centre, release D, then take over #1 from the bearing row. Motor with
W. At the east end, #3 carries Wisp #4. Atlas #5 handles barrel #6 with H
and G, then M, K and N. In Salvage, pilot #1 while inspecting #2. Tow,
advance on W and Release. T selects the existing nearest fitting. A tow
can stretch, snag or break. In Timber spillway choose Share Structures while
paused, play for a second, pause and use Pick shard on the timber at 232,212.
Split cuts that body with the existing Structures command. Switch back to Paint
for Acid in the left tray. Restore start ends the lease with confirmation.

Bearing rows use current Rapier upward contact impulses or identity-checked
virtual suspension reactions. They identify the part being supported, which
can be a crane hook resting on a barrel. They do not imply the full weight
is supported. The two travel values are cargo and support displacements
over a rolling window of up to 90 completed steps. Three missed samples
may be visible in the history. Only current bearing enables a transfer.
The separate last-contact notice never grants control. The observer is
opt-in, capped at 64 current pairs and 2,048 scanned reports per interval.
It reports truncation and pressure on contact buffers. It applies no forces.

**Windows evidence.** Main, Godot 4.7 Compatibility and TITAN RTX, private
Phase 3 runtime. In the graphical runner (360 s/case) tideworks passed
42 checks with both pairs in the same session. Scout travelled 20.48 cells
east on 22.09 cells of platform travel over 90 loaded steps. Wisp travelled
16.21 on 16.38. The grabbed barrel rose 23.3 cells and dropped after release.
In harbour-tow (23 checks), the tug advanced 63.71 and the passive skiff
56.78 with a measured nonzero line load. In drive-breach (44 checks), 223,460
of 285,600 Water quanta reached the lower bay by tick 193. Acid subsequently
consumed 119 Wood cells. A first run showed raw material channels on the
chart and leaked a discarded Label. The corrected run used the catalogue
and exited cleanly. These are scripted desktop exercises, with ordinary
controls and real physics. No claim of arbitrary hull fracture or Web parity.



**Planned regression ladder.** Start with piloting two registered actors and
editing native Water terrain. Next verify actual aircraft contact on a moving
deck, a tracked machine boarding and displacing the hull, and a fracture opening
a flood path. Add chemical attack and cargo handling. Record accepted poses,
contact partners, impulses and material accounting. Coexistence, wake flags,
rewound moves and graphical overlap alone cannot qualify these cases.

## 7. Authorable gameplay

### Helm and Toggle hold

Local Windows experiment, 22 December 2026. Click **Helm** beside
the course radio or use **Drive → Toggle hold**. Ctrl+K → Helm also
opens the strip without changing the input mode. It occupies a layout
row outside the World. The session starts in ordinary hold-to-move.
With Toggle hold on, resume, release physical controls, then tap a letter
or click it. Arrows share the same axes. Tap again to release that axis
or tap the opposite to reverse it. Scout only latches A/D. Its S brake
stays momentary. Wisp and Runner also latch W/S. **Release all** clears
both axes and the pilot lease. It does not stop physical drift. Close
the row to turn off Toggle hold. Focus follows the current pilot.
Take or Inspect on the radio locates the next job while paused.

The latch belongs to the local input producer. The session still
admits and expires commands. No new saved fields or World authority.
Pause, focus loss, editing a text field, pilot changes, Retry and Test
Play boundaries discard movement. Held keys must be released first.
The Eraser shortcut selects the ordinary PAINT tool. Shot saves the
viewport only. Trace toggles a local buffer of 512 event or continuous
step records. Stop it to write a helm-*.json in user://. It records
direction events, admitted axes, completed actions, stage outcomes and
a first changed on-screen pilot pose at engine post-draw. Wisp uses
torque and negative thrust in XY, Runner uses steering and negative
propulsion, Scout uses drive and brake. A changed pose can reflect
drift. Travel direction is a screen-axis observation, not propulsion
causality or measured monitor latency. No input replay or duty cycle.

The seven-file DevRig import at 2a50dadd1665 matches source-changes.json
against 047a8d743f8f. The local Windows rendered pilot regression
uses test_workbench_toggle_hold.gd with --pilot-by-instance --panorama
--desk --compose --drive --playbook --independent-simulation --yard-workers=6.
Use the isolated evaluation player, Godot 4.7, Rapier 0.35.2 and
native DLL 25f089c088e498fdfad94d604be3e2841da92f332f252ad51f980c273cf5e98f.
This does not repair the Windows or Linux production provenance records.

### Put the Kettle On

**Local Windows experiment, 22 December 2026 · Wideworld22.**
On Windows, open Maps → Put the Kettle On or use `--kettle`. One
8192 × 1024 World holds eight districts, four live pilots, fourteen radio
jobs and four Fieldwork surveys. The original Wideworld and its starts are
unchanged.

* Scout clears burning magnesium from the road or cuts the timber hatch in
  Tin Row and takes the low road beneath it. Both meet at Crane Court.
* Wisp climbs the open shaft to the cistern. Pulling its plug fills the
  canal far below. That lifts Runner over the line at the weir, lights the
  sodium cups along the overhead flume and feeds the kettle.
* Stoker follows the flume down to the kettle, drops the sodium and pours.
  Without the rain Runner stops at the weir. Restart returns to tick zero.
* The map runs on Wave Flow, also in a session started with `--workbench`,
  whose ordinary Water is PressureFlow. Saved copies do too, as long as one
  of the original surveys or jobs keeps its name. It is a loan: the next map gets the
  session's own water back. A choice made in the Water Lab stands.
* The camera follows the current driver, because legs run past one screen.
  A survey frames its subject. Resuming brings the driver back into view.
* Route, water, machines and jobs live in `workbench_kettle.gd`. Each
  district's art is its own `depth/workbench_kettle_<district>.gd`.
  `KETTLE_ONLY=cut,kettle` loads only those while one is being drawn.
* `test_workbench_kettle.gd` drives the route, `--low` the detour and
  `--fail` the dry run. `test_workbench_kettle_author.gd` covers undo, save,
  reopen and Test play. Save records the authored start, not live water.

### The Moon Is Overdue

**Local Windows experiment, 21 December 2026 · Expedition21.**
On Windows, open Maps → The Moon Is Overdue or use the
`--overdue` launcher. Keep Whole for the continuous expedition. The same
three live pilots share one 8192 × 512 World across eight districts.
The radio changes view or pilot without moving a body. Each vehicle
stamp pauses the run. Release the controls, take the next job, press P,
then drive. Scout crosses the viaduct with D. Wisp lifts with W. Runner
uses W over the wreck and reef. The water in the cloud actually falls
into the bay. The postal art lives on editable STRATA planes.

At a material job press Inspect. For a manual breach, right-drag through
the plug **while paused**, then press Watch. Use Cut + run or Light + run
where offered. Leave the strip at 180 ticks for this route. Measurements
begin after the edit, so playing before Watch can spend the charge.
The field tally includes optional experiments. Results on the radio
shows the course splits. Use Ctrl+K → Radio to bring the strip back.
Save before cutting, or use Test for a disposable copy. A linked
expedition test opens running in compact Studio. Use Return to go back.
The original full toolbar included unrelated boat controls over Scout. Even automated
gate cuts are ordinary PAINT edits to the start. Load an untouched start
or open a fresh map to reseal gates. Reset progress alone leaves edits.

Studio → Course and Edit checkpoints share optional radio lines (clue
and success reply, up to 100 printable characters each). A Fieldwork
step links one uniquely named survey and takes its region. Define the
gate, material, signed change and region in Fieldwork → Edit. Unlink
before renaming, moving or deleting the target. Changing the surveys
on a linked course resets progress. A stamp needs a successful live
count change during the current step in the same installed session,
epoch, generation and course attempt. Neither a prior result nor Try
copy can bank credit. Survey splits use actor zero and the physical
clock, with both native sample ticks in the local evidence. The child
returns splits only for its unchanged route and survey definitions.

Require power is optional for a named pilot on Mark, Pause, Pilot and
Carry. Six consecutive completed steps must show matching command,
actuation and positive progress along the drive vector, totalling at
least one cell. Tracks use signed traction without braking, a propeller
needs wet thrust and a powered PixelFlyer needs engine thrust. These
are concurrent observations, not a causal decomposition. A powered
zone must first be entered from outside. Rebuilding power while still
inside counts after a momentary loss of grip. Powered Carry keeps the
ordinary bearing and travel rules and requires support throughout the
credited powered interval. Unpowered routes keep their prior rules.
Omit the flag to allow drift. Older readers can reject these optional
fields and the survey action. Course capacity remains sixteen.

Reproduce from the Windows player with its Godot executable and
`--path godot --script res://tests/test_workbench_overdue.gd -- --pilot-by-instance --panorama --desk --compose --drive --playbook --independent-simulation --yard-workers=6`.
Run `test_workbench_expedition_studio.gd` without `--playbook` for
authoring, reopening and stale receipt controls. Use
`test_workbench_powered_order.gd` with `--drift` for the matched Air Mail
comparison. Keep each writable profile separate. The local Expedition21
evidence folder binds the script source, runtime, player archive, logs
and rendered captures. This experimental successor of 12cfcc1cdaaa
retains the Windows native library with SHA-256
`25f089c088e498fdfad94d604be3e2841da92f332f252ad51f980c273cf5e98f`.
Rendered local development run `night` (base plus recorded script
overlays, 360 s limit, 1600 × 900, blit, Whole, six requested workers)
completed twelve steps with 107 checks on the 5600X and TITAN RTX.
The first terrain draft leaked 8196 Dust into the receiving bowl before
the last cut. Sealing the shoulder gaps brought that to zero, followed
by 4104 after release. A downhill grip interruption first stranded Scout
inside a powered zone. It now earns the stamp after regaining traction
inside. In `parcel`, ordinary drift finished at step 719. Powered drift
did not finish at that boundary. The loaded powered trial finished at 241.
Production provenance and other platforms remain separate.

### Dispatch and the on-map course editor

**Local Windows candidate, 21 December 2026.** Open Studio → Drive → Course
while paused. New arms a rectangle on Play. Drag the corners, assign a
driver, choose an action and, if needed, a second actor. Set Grid for a
coarser block. Drag Move inside the box or nudge it. Add or Apply changes
the course. Double-click a stage to frame it, use the arrows to reorder,
then Try course to drive. Save start preserves the recipe in Setup v2.
The separate checkpoint window still accepts Paint selections.
Remove references before deleting an actor. Older readers can reject the
four new actions. A level contains up to sixteen ordered steps.

* Mark, Pause, Pilot, Release and Together still require entry from outside.
  Together checks simultaneous presence. Use Carry to require real bearing.
* Board transfers the pilot to the specified deck after ten loaded steps
  with both roots inside and at most one cell of relative horizontal slide.
  Tracked cargo must latch its brake. Carry pauses with both roots in the
  zone, current bearing, at least 24 bearing steps and 85% coverage in a
  rolling window of at most 90. Four consecutive misses break the trip.
  Both must travel eight horizontal cells in the same direction.
* Tow requires a boat and a line to the named root under tension at both
  ends of a six-cell trip. Slack is allowed between those readings. Both
  roots must finish inside. Lift requires the same crane pin, five cells of
  actual rise from hook height and the specified barrel inside the zone.
  Both actions pause. These four work actions can begin inside the zone.

The course consumes completed physical steps from the installed World
and epoch. No pre-stage contact history counts. Drive and the course can
independently request observation. Switching tabs does not drop a job.
Contact cap warns that individual bodies filled their report buffers.
Progress lists the physical steps and measured work at each gate. A
held action needs a reset. Commands → Course → Reset progress leaves actors
in place. Drive → Restart restores the authored start and first driver,
discarding live changes. All course results belong to this run only.

Try Mixed yard → Dispatch · Night shift for the west ferry and Atlas on
one map, Air mail for a Wisp ferry run or Lifeline for the rescue tug.
The ordinary launch options are --mixed-yard=dispatch, --mixed-yard=airmail
and --mixed-yard=lifeline with --compose --drive --pilot-by-instance.
The rendered runner cases are dispatch, airmail, lifeline and course-studio.
See workbench_course_designer.gd for staging, workbench_route.gd for
step ownership and workbench_work_orders.gd for the physical evidence.

**Direction.** Build scenarios from ordinary documents plus optional objectives,
trigger conditions and bounded actions. Evaluate progress against acknowledged
state. Submit effects through existing actor or World commands, handle refusals
and define reset behaviour. The player can switch back to editing the same
canvas. Keep isolated workshops as specialist diagnostics during migration.

## 8. Continuous qualification
### Runs and returning a playtest

**Local Windows candidate, 21 December 2026.** Runs opens a movable
comparison panel. Choose To pause or a wall duration, Record, then P if
paused. Stop, pause or the end of that duration ends a measurement. Close
the panel or fold the layout to free the viewport while sampling. Select
a run, Pin A, then compare a second drive. Paths shows pilot centres in
mint and the pinned path in gold, sampled on accepted physics steps.
Paths can be compared on equal extents. Different starts or controls can
also have equal extents. The comparison makes no claim of matched inputs.
Export writes a new user://playtest-runs JSON file and copies the path.
Paths and results are session-local until exported. There are six recent
results and at most one pinned reference. No recording by default.

The reference for each attempt is the installed World, worker, generation,
backend and actor epoch. Ownership changes interrupt a run. Only observed
process intervals count. Rates use all elapsed intervals and independent
native, actor and engine draw deltas. FPS here is submitted draws, not
monitor scanout. Gaps p95/p99 and JSON sample columns use the last 4,096
process intervals. The chart shows up to 80 periodic summaries. The path
holds up to 1,536 points per run. A missing timing or counter is -1. Cost
means use distinct observed snapshots. Skipped snapshots have no invented
cost. Shared Structures counts actual committed intervals and separates
Rapier segments. Its synchronous pump has no asynchronous worker timing.
Actor-free Structures is outside this recorder's scope. Under Drive the
live job now consumes only the named pair on the accepted step. An index
rebuilt with each actor roster resolves sparse pilot IDs.

Test play opens the authored start in another process. The editor snapshots
authored values on its main thread. A single writer serializes and hashes
the detached start. The headless profile launcher in
`workbench_test_boot.gd` checks the envelope without loading authoring tools.
Optional panels load on first use. Main and the Workbench still load on the
guest's main thread for native extension safety. Cancel can wait for the
current load or file write. The parent keeps polling and only retires the
private directory after its writer and processes finish.

The installation receipt proves simulation progress. Interactive readiness
also requires a drawn play frame with the loading screen removed and, when
requested, the live Breakable bar visible. The editor logs
`WORKBENCH_TEST_PLAY_READY` on observing that receipt. Cancellation during
startup cannot credit the course. An explicit
starting pilot takes precedence over a named first driver. Return ends the run and sends verified
course progress, splits and simulated time back to Runs. A successful
round trip can be a partial course. Missing final data is not a finish.
Progress never migrates into the editor. Pressing Play in the editor
continues that original World. The handback has its own setup digest
and does not replace a full gameplay save.

Local Windows follow-up, 21 December 2026. Both Test play processes
use the executable that opened the editor. Only the editor binary accepts
the project directory override. The release template finds its adjacent
project. The original packaged test exited before creating the guest
while tests under the editor binary passed. Check the actual release
button as well as the script. The isolated guest must draw the installed
World and the editor must resume at the same tick and pilot after return.

Since 26 December 2026 the copy opens with the editor's renderer and light.
It used to open unlit in the compatibility renderer whatever the editor
showed. When Breakable is on in the editor, Test is available and the copy
breaks too, including after Again. Jobs finished before the copy became
breakable are not counted. The look travels in `look.json` beside the start,
and anything but a known renderer is ignored. A result from a breakable copy
counts only while its size, machines, jobs and surveys are those that were sent. Checking a large layered start
is one pass over its boxes: Put the Kettle On opens a copy in 14 seconds
where it took 34.

Run the desktop runner groups playtest and harbour-pace, plus pace and
measure-shared. The save pair draws a custom Wisp delivery and reopens
the same bytes in a different process. The four harbour arms repeat a
six-actor pier crossing with and without Studio, Drive and recording.
See workbench_runs.gd, workbench_run_recorder.gd and workbench_test_play.gd.
The staged Windows build is independent of the production DLL records.


**Required for each affected combination.** Exercise ordinary placement,
pilot transfer, a real interaction, editable materials, save/reopen, cancellation
and capacity refusal. Test stock and opt-in controls on matched starts. Record
platform, source, runtime, native and physics steps, render performance and
step costs at a 60 Hz target on normal and busy scenes. Test restored starts
in a fresh process before claiming durable portability. Preserve negative
evidence and distinguish desktop from Web. Add repeatable mixed checks to the
applicable regression suite as each path becomes available.

## 9. Comprehensive Workbench UI and UX
### Desk and Find

**Current local Windows candidate · 21 December 2026.** Select Desk on
the ordinary toolbar or start with `--desk`. The left rail changes task and
the right rail inspects the selection. The pilot can differ from the selected
actor and the Boating target. Desk → Full toolbar restores the original
controls. Canvas folds both rails temporarily. View controls rulers, camera,
text scale and instruments. Keep Stop reachable even with the shelf hidden.
A narrow window condenses modes into one menu and shares the rail between
tools and their inspector. Desk → Saved layouts stores up to 24 named
arrangements in the private profile. These remember Studio mode, visible
panels, context, rulers and preference settings, never simulation state.

Use Ctrl+K to search actions or Find to locate parameters and inspect
bindings. Choose an area or pin up to 12 favourites. Recently used actions
are session local. Search does not save text. Find builds its inventory on
demand from the mounted editors and registered commands, including view
routes, context, pilot help and descriptions for advanced panels. Where
available it reads values, ranges and staged status from the owning control.
Selecting a result enters the existing editor. It does not apply changes.
A live action can still refuse when the selection or mode changes. A closed
dynamic inspector can offer only its entrance until it has controls.

Use `--cases phase9 --graphical` with the serial Workbench runner. In
the development Desk fixture the index exposed 446 entries on Night Shift.
See `desk/controls.json` for this fixture and `desk/small.png` for a
960×640 client at 150% text. An entry can be a control, endpoint or context
hint. This count does not certify exhaustive parameter metadata on all maps.
Separate pilot controls are created only when mounting a layout. Temporary
window reflow owners no longer allocate unattached checkboxes.



**Approved direction.** Inventory every feature and user parameter. For each,
record its visible path, current value, units, valid range, staged versus applied
state, reset, disable or exit action, persistence and applicable context. Resolve
missing routes and duplicate controls. Include advanced options without crowding
the canvas. No category may monopolise the workspace.

Use the owner's [PrettyPlasma dock](https://github.com/techrote/prettyPlasmaWEBGPU/blob/d4f1baf6ba774304ae642b09166fcd4c453b8621/src/application.js#L814-L888)
and [XenoField controls](https://github.com/techrote/XenoField/blob/e6bdf5e741a69976be81066329cecda4cd6e20f6/src/ui/ui.js#L13-L54)
as design references. Keep compact tool groups, discoverable advanced controls,
numeric precision alongside sliders, collapsible panels, visible active state,
a way to hide tools and recover the layout, and presets scoped to their target.
Give each gesture to exactly one of field editing, panel movement, painting,
camera or piloting. Verify keyboard and pointer focus, switching, scrolling,
resize, clipped controls, viewport space, and hidden-panel cost at realistic
desktop and portable sizes. Apply these principles to each increment before
the comprehensive pass.

### Interaction references

Take the ordinary [GlyphPoint Studio](https://techrote.github.io/glyphpoint-studio/)
editor as the spatial reference. Keep frequently used tools in a narrow rail,
put settings for the selected tool in one contextual row, and keep the material
palette and layers within reach of the canvas. Coordinate rulers, zoom, cursor,
active target and recovery state should be legible without opening a lab.
Use the owner's GlyphPaint Home view as the grouping reference. Clipboard,
selection transforms, brushes, shapes, outline, fill and two material choices
belong together. Do not import the scientific example or give one domain's
inspector permanent screen space. Access to the original full controls must
survive collapsed, narrow and scaled layouts.

## 10. Cohesive map authoring
### Patterns and Copperlight

**Current Windows candidate · 21 December 2026.** On a paused supported
map choose Studio → Paint → Patterns. This enables the layer stack if
needed and selects Scripted when starting on Play. Choose a static plane.
Stamp uses the top left corner. Tile repeats on a global grid. Local starts
the pattern at the selection. Ribbon uses a directed centreline. An arrow
nudges a manual preview one cell, Shift eight. Rotate or mirror it, choose
Infill to skip occupied samples or use Remap materials with A and B. Sample
captures a rectangle of up to 128 by 128 native material IDs. Name and Keep
it for reuse. Empty always preserves the underlying material.

Protect adds an edit-session rectangle for this tool on one plane. It
survives closing the rail on the same document. Up to 32 such rectangles
constrain manual motifs and batch proposals. This is not a general lock
or a saved property. Use Layers for the plane's own lock. Exchange handles
pattern data. Recipe accepts proposed placements. Neither calls a provider.
Use Example or Copy brief to get started. Review on canvas shows the
combined proposal. The operation arrows select the highlighted bounds.
Original and Preview compare at the same camera. Apply commits one reviewed edit.
Undo belongs to that plane. Stop or Esc discards the preview. Apply or cancel
before Save start or Test play. The editor never flattens a layered start
as a side effect. [STRATA](../systems/strata-workbench.md#patterns-in-studio)
defines the exact review and storage contract. The ordinary Play art inspector
and its native batch ledger remain separate.

**Copperlight** is a pair of layered variants of Night Shift and Air Mail
on the same 1024×512 Tideworks geometry. Its hanging terminals and cable
network reuse the same material motifs as the personal shelf. The ringed
sky, silhouettes and hanging freight are scenery. Deck, water and crane
still operate on Play. Edit scenery, try Play only and run the route from
the same view. Use `--mixed-yard=copperlight` or `--mixed-yard=skyletter`
with `--pilot-by-instance --compose --drive --desk`. To enter the artist's
view use `--patterns` in place of `--drive`. The seed pins are 52107 and
52243. The [ACAC suspended-city study](https://github.com/techrote/ACAC/blob/2b6a3221f7fd57f68e8f7c577a5e2939c603c2ad/research/trials/GEN-suspended-city-asset-application.md)
informed continuous trim, safe connectors and review in the real material
renderer. The maps and shelf artwork here were created for this Workbench.

Use `--cases phase10 --graphical` with the serial runner. In Windows
development runs on the private Phase 3 native library the reviewed cable
and beacons changed 1,059 IDs with 88 masked samples. A single Undo
restored the prior fixture. The shelf and layered start reopened in a
second process. West delivered the vehicle and raised the load 5.01 cells.
East carried Wisp 29.00 cells with observed bearing throughout 90 steps.
These are scripted gameplay measurements for these two routes.
A desktop check on db3fb835811e found that Compose reopened Scene over
Patterns during initial installation. Manual placement and Undo worked.
The launcher now consumes exactly one requested view after installation,
with Patterns or Paint taking precedence over the general Scene option.




**Approved direction.** Workbench is both the map editor and the place to play.
Start with a generated district or a blank canvas. Paint materials, build
decorative depth, add actors and a playable objective, review an agent proposal,
test the route, then return directly to the authored map. A player should be able
to change a landing surface and retry without reconstructing the level by hand.

**Current boundaries.** [STRATA](../systems/strata-workbench.md) borrows Play.
Scripted, Effects and Background are decorative. Their clocks, edits and
ownership differ from live collision. Preserve plane-specific history, limits,
visibility and locks. Ordinary Play invalidates paused paint history.
[Art batches](../systems/workbench-direct-art-batches.md) use bounded commands
and revision checks. A general agent operation cannot assume a decorative
target or bypass a Structures lease. Flatten captures material identities and
loses information. Keep that operation explicit.

**Planned workflow and acceptance.**

1. Show one shared target across pointer, keyboard, stamps, module placements
   and agent proposals. Expose active plane, lock, visibility, primary and
   secondary material, brush bounds and whether an edit affects physics.
   Offer preview, exact cell selection, copy, transform and transparent paste.
   Identify edge conflicts before applying. Keep existing refusal rules.
2. Review proposals at the same coordinates as the source. Compare original,
   proposed, protected, changed and accepted cells with an optional inspector,
   per-operation navigation and jump to region. Make skipped or overwritten
   cells explicit. Allow stage or plan approval according to existing policy.
   Stop at bounded command boundaries. Record accepted work after partial
   completion, revoke stale proposals and keep secrets outside authored maps.
3. Use the [ACAC layered study](https://github.com/techrote/ACAC/blob/d2e349dfa2a7578c75035c1666da221c75f8f2e4/research/trials/ACAC-017-024-layering-and-shared-mural.md)
   for protected base and disjoint edit tests. Treat the [gallery](https://github.com/techrote/ACAC/blob/d2e349dfa2a7578c75035c1666da221c75f8f2e4/docs/GALLERY.md)
   as design input. Do not infer live authority or overwrite permission from
   offline compositing. Keep manual and approved agent actions in a coherent
   undo sequence for each supported target.
4. Follow the [ACAC three-canvas trials](https://github.com/techrote/ACAC/blob/06a2bf8b4bbb29c11a934b6e1afd907f7f97b49c/research/2026-12-20-three-canvas-masterpieces/README.md)
   from named save to material comparison, spawn, settle, actual control,
   goal and restore. Use a reversible test-play boundary within Workbench.
   Restore the edit document, camera, layer, selection and undo state. Require
   a reviewed difference before carrying simulation changes back into artwork.
   Test interruption, safe refusal, fresh-process reopen and visible play
   separately. Preserve the distinction between a playable path and a pretty map.

## Mixed inlet checkpoint — Windows, 20 December 2026

**Current on this candidate.** Start PixelBoats at the inlet. Open **Authoring
tools**, then **Actors & sources**. Set X to 405 and Y to 120. In
**Configuration…** choose Wisp and **Place at Workbench X/Y**. Use **Pilot
inspected** and close the panel before driving. Press P and W. Return to the
existing Inlet Runner through **Pilot**. To add further vehicles use Place.
Selecting an absent model through Pilot can replace the inspected actor.

The old behaviour reopened this mixed save with both compact views selected.
Flight view captured paint input. In `shared_workbench.gd`, one activity
view now owns the shelf. Restoring Controls exits the compact view.
`pixelflyers/workbench_flight.gd` binds weather independently of choosing a
dedicated flight start. Flight & Wind Lab → Flight & atmosphere has separate
Sky, Clouds & plumes and Wind field toggles. These affect display only.

**Windows evidence.** Base `246165d9958c00bedbee849c3a2736595bef8f7d` plus
the four view scripts and the mixed regression. Godot 4.7 stable 5b4e0cb0f,
Rapier2D 0.35.2, native SHA-256
`da9ebcc6c89403a07cdf45cfb893c13473ec6658af5b84ba35afbe29809e5e14`,
Rapier SHA-256
`8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Use a disposable profile and run from the checkout with a 150 second limit.

```sh
godot --headless --path godot --script res://tests/test_workbench_mixed_inlet.gd
```

The 768 × 512 stock inlet passed 46 checks including native Wave driver
activity, two different bodies in the same Rapier space, pilot transfer with
unchanged session and World generation, live painting, authored save/load,
painting after reopen and independent overlay controls. Wisp rose from
Y 120.57 to 106.44 over 32 physical steps. The 100-step boat segment reported
101 native steps at 59.96 Hz. A display sample can straddle the native interval.
The initial strict Dictionary comparison flagged aircraft integer fields parsed
as floats. Full precision JSON comparison in the decoded document domain
confirmed the values survived. This does not establish deck contact, sustained
60 Hz, fresh-process recovery or visible quality.

The headless full Workbench tests passed 280 boat checks (360 seconds allowed)
and 277 flight checks (900 seconds allowed). The flight panel passed 79 and
weather presentation passed 90 checks. No native implementation, dependency
or storage schema changed in this checkpoint.

## Tracked checkpoint — Windows, 20 December 2026

**Current on this candidate.** In Actors & sources → Configuration… choose
PixelTanks → Scout crawler, Place at Workbench X/Y, then Pilot inspected.
Use A/D to drive and S to brake. Create hard ground first. The optional
`pixeltank_scout` model uses the existing sampled PixelTanks suspension and
drive through one shared Rapier chassis and one matching World proxy. Rollers
and belt markings show the sampled track, without an additional collision
owner. Human handback uses the scripted driver if supported and otherwise
the passive controller. The 78-entry default roster and legacy `scout`
remain distinct. This adapter does not provide granular bearing, the Track
Runs traction experiment, articulated fleet, attachments or amphibious drive.

**Evidence.** Use the Windows runtime and command above with
`test_workbench_tracked.gd` and `test_workbench_actor_catalog.gd`. On the mixed
inlet checkpoint with the tracked files in this change, the headless tests
passed 50 and 532 checks. The hard platform was at (240,218), 470 × 8, with
Scout at (348,180), Wisp at (405,120) and Inlet Runner in native Water.
Wisp rose, the boat applied thrust and Scout drove about 36 cells over 90
steps before braking and reversing. Handoffs retained the session, space,
worker and World generation. Invalid placement preserved the previous roster.
The authored start reopened in the same process with all three actors.

## Loaded support checkpoint — Windows, 20 December 2026

**Current on this candidate.** Structures / Mechanics… → Mechanical authoring
canvas → Load scene → Enable. Settle, pause, then Select support… and zoom
before dragging a PAINT selection. Reopen Structures, check the origin and
size and choose Withdraw Wall. Select up to 256 ordinary World Wall cells.
The native owner checks the paused source and full region before removing
support. A successful live edit clears undo history and leaves the authored
start unchanged. The existing actor-free, single-plane lease still applies.

**Evidence.** On the tracked checkpoint plus the support change, using the
Windows runtime above, headless `test_workbench_mechanical_support.gd` passed
47 checks. The cumulative Workbench and repeat-split tests passed 124 and
552 checks. At tick 182, withdrawal of 64 × 4 at (56,464) did not advance the
World. All four blocks woke. The loaded block descended four cells by tick 214,
its neighbour zero. Removing the next four rows opened the floor. By tick 246
the first block fell another 21.84 cells, with 512 Wall cells removed and no
timber lost. An overview rendered 422 pixels high cannot address every one
of 512 rows at that scale.

## Proposal inspection checkpoint — Windows, 20 December 2026

**Current on this candidate.** Art batches → Collaborative → Proposal →
Inspect changes. Step through a predicted difference at cell resolution and
compare source and proposed material IDs. Go to cell records the previous
camera view. The marker is presentation only. Use stage inspection for the
difference after its ordered predecessors. Conflict review shows total count
and up to 32 examples with reasons. The active mask has a bounded offset
index (at most 1 MiB). The existing 9 MiB projection cache, generation checks,
approvals, transaction limits and network policy remain in force.

With these inspector changes and the Windows runtime above, headless
`test_art_cell_inspection.gd` passed 37 checks including stage precedence,
net changes and invalidation. The original collaboration workspace passed
114 checks during development. These checks use local proposals. They do
not establish live provider operation or agent writes to decorative planes.

## Finish region — Windows, 20 December 2026

**Current candidate.** Pause. On Play choose PAINT Select and drag a rectangle.
Search **Finish region** in Ctrl+K to set, remove, retry or hide it. Pilot in
from outside. Only consecutive completed physical steps with the same owner,
body, epoch, pilot and valid pose qualify. A leap entirely over a narrow target
can miss. Progress is per run. The marker has no input or collision authority.
This is one objective, without a scripting language or automatic World effects.

Authoring adds an optional `finish_region` to Setup v2 with whole-cell
`[x,y,width,height]` within the World. Other documents omit it. Older strict
readers will refuse a start containing it. Remove the region before exporting
to those builds. The ordinary document retains the rectangle without a score.

**Evidence.** Windows headless using the runtime identified above and the goal
changes with the developing Studio controls, `test_workbench_goal.gd` passed
66 checks. Wisp armed at Y 120.57 and entered [340,40,128,79] at step 25.
Paused placement and dragging with Grab, including release inside the region,
earned no finish. Pilot handoff reset progress. The save after winning reopened
as the same authored document. Mixed inlet passed 46 controls.

## Studio workspace — Windows, 20 December 2026

**Current candidate.** Ctrl+K → Workspace · Studio, or Workspace → Workspace
preset → Studio. The same preset can be retained through Save interface
preferences. Hide studio restores the horizontal space. Instruments shows the
performance and available boating and flight readouts. Switch to Classic to
leave. Studio uses the normal World viewport, material menu, brush, control
shelf and input guards. On narrow windows switch between Tools and Palette.
Scroll the chosen panel to reach lower controls. Type a material name or exact ID.
A selects the paint material. B selects the secondary material used by
Creative… operations such as Replace. Swatches show base colours only.
All existing PAINT tools are searchable by name in Commands.

Open STRATA Theatre to enable the layer stack. Select the plane on the
inspector. Lock and visibility use the same layer owner as Theatre. Only Play
has physics. Advanced PAINT shapes remain Play tools. Click Finish to use a
Play selection for an objective. Save… opens the named-start fields. Selecting
a workspace never approves Art, creates a layer stack or replaces a World.

**Evidence.** Using the identified Windows runtime on TITAN RTX with
OpenGL Compatibility, the developing Studio controls passed 67 checks in
`test_workbench_studio.gd`. The first 960 × 640 pass left 202 pixels of height
and an empty filter showed no results. The compact readout toggle and filter
correction restored the list and yielded viewports of 704 × 428 at 960 × 640,
832 × 533 at 1280 × 720 and 1472 × 944 at 1920 × 1080. Instrument visibility
updates through the normal status poll. The test checks restored offsets, a
150 percent text setting, actual canvas clicks, locked and hidden layers,
input isolation and preference round trip. Headless maintenance regressions
passed 139 command, 79 input, 71 layout and 203 professional UI checks.

## Transparent Play paste — Windows, 20 December 2026

**Current candidate.** Select and Copy. Under Creative… enable Transparent
paste · skip Empty. Paste now leaves the destination under copied
Empty cells intact. Disable the option to paste Empty again. The preview
skips the same cells. The entire source footprint must fit, even if the
clipped portion would contain only Empty. An all-Empty transparent stamp
is refused. Right drag remains an eraser. Play transforms still include Empty.
Decorative STRATA transforms honour Skip Empty as described in section 10.

**Evidence.** On the Studio checkpoint plus the PAINT change, the
Windows headless test `test_paint_transparent_paste.gd` passed 47 checks.
A four by two stamp over Metal verified both paths by reading native cells,
including Undo and Redo. The test compares preview spans and checks the
unchanged Flip H path. It does not score the visual quality of the preview.

## 12. Wideworld — Windows, 20 December 2026

### Meridian and Fieldwork

**Local Windows experiment, 21 December 2026.** Meridian is an authored
Wideworld variant. The same 8,192 × 512 Play grid carries Scout, Wisp,
Inlet Runner, the hopper charges, sluices and a severable Dust fuse.
Camera stops are bookmarks. Background, effects and front are editable
STRATA stamps and stay at tick zero. Water, fire, actors and gravity
belong to ordinary Play. No per-district World, catch-up, separate weather
physics or new solver. Signal Reach, Whole and the streaming study retain
their separate semantics.

* Start with `--meridian --desk --pilot-by-instance` for Whole or add
  `--wideworld-signal --signal-tight` for the opt-in camera and basin.
  `--meridian-play` uses the same authored Play edits without scenery.
  `--survey=6` frames Cinder. Try D in Scout, W for Wisp or Runner.
  Show rails returns the tools. Use Find → Meridian to recreate the
  layered map from another panorama-enabled start after saving your work.
* Fieldwork is optional on ordinary authored maps. Find → Fieldwork →
  Design surveys lets a map maker draw a receiver and, optionally, an
  independent edit rectangle with a named material. Mint marks the
  measured region. Amber marks the edit. Save start keeps the goals.
  Cut, Light or Paint + run changes the actual start through PAINT.
  Running clears paused edit history. Watch measures without a gate.
  Choose an interval or Until P. Pressing P early samples the shorter run.
* Try copy uses a fixed interval and a disposable **Whole** start.
  It performs the gate on that copy and comes back automatically.
  The editor compares the previous copy at that interval and reports
  actual ticks. At Cinder try the intact fuse, draw Wall through the middle
  from above to the wood, then try again. Paint, undo and retry without
  running down the original. Only finite measurements return.
  An early close returns no fresh result. Restoring a start clears results.

A survey counts matching stored material IDs. A Water cell may have a partial
fill. Counts do not establish conserved volume, unique causality or a replay.
Fieldwork borrows two PAINT context reads, first after an acknowledged gate,
then after native pause and publication agree. The same World, authored
generation and region, advancing operation and tick, complete readback,
and no intervening PAINT actions are required. Automatic pause uses the
published tick, so the accepted interval can be longer than requested.
No second consumer of the worker mailbox is introduced.

**Windows evidence.** Rendered development run `east3` on Main with the
private Phase 3 runtime, Godot 4.7 Compatibility and TITAN RTX, under the
180-second desktop runner. The Meridian route visited every district in
one World. At 181 ticks per survey the changes in order were +2622 Sand,
+1760 Sand, +1323 Rust, +4226 Water, +3002 Sand, −1548 Dust, +4792 Water
and +5472 Dust. With a hand-authored divider the copy retained 774 of
1350 Dust cells. Without the divider it retained 0 of 1548. The parent
stayed at tick zero. Drawing both boxes, saving an additional goal and
stamping at x=7618 survived fresh-process reopen. An earlier trial sampled
before pause publication and was refused. An earlier timber target
showed zero loss over 181 ticks. The fuse tests a distinct effect.
Reproduce with `--graphical --cases fieldwork-reopen meridian` on a
prepared Windows player. The new 8K layered cases require Windows.



**Current candidate.** Run `godot --path godot -- --wideworld` or pause in
the ordinary Workbench and search **Wideworld** in Ctrl+K. Creating the map
from a current scene requires confirmation. The launch goes through the
feature launcher, shared setup, actor catalogue and native installation.
`workbench_wideworld.gd` supplies the ordinary rectangular edit recipe.
`workbench_wideworld_tour.gd` binds the eight stops to the existing camera
and pilot controls. Show or hide stops restores the tour on a reloaded
8,192 × 512 start. These are fixed map positions. The artwork can be changed
independently of the prompts. The previous camera view is available through
Alt+Left.

| Stop | Try this |
| --- | --- |
| Beacon Field | Press P and drive the Scout right with D through the finish. Brake with S or reverse with A. Pilot Wisp with W and A/D. |
| Ochre Exchange | Pause, choose Eraser at radius 12 and click (1370,333). Play. Try the matching rust hopper. |
| Highwater Arcade | Cut the amber sluice under the raised Water channel. |
| Signal Reach | Pilot Runner. W applies throttle, S reverses and A/D change pitch. |
| Leviathan Strand | Release the sand in the fossil's jaw. |
| Cinder Kilns | Ignite timber and try cutting a firebreak. |
| Prism Hollow | Empty the glacial pool into the cavern. |
| The Orrery | Catch the falling dust below the brass rings. |

The original route below exercised the hopper. The later paired sluice
test also exercises Highwater and Prism. The other edits are suggestions. There are 5,642 stamps and 8,625 compiled rectangles
against a capacity of 32,768. The recipe contains 132,180 Water cells. It
does not install a separate simulation, an infinite water source or a new
Water law. The eight stops have one lifetime, even off camera.

**Reproduction.** Use the Windows runtime and DLL pair recorded above.
Source is `69cd113d141b7fc07832a4c8d07e727fdd2d51f7` plus the Wideworld
change in this commit. With an empty disposable profile, run the following
commands from the root. Set `CYBERSAND_PIXELBOATS_OUTPUT` to an empty
writable directory and reuse it and the profile for the second process.
Allow 150 seconds per run. The camera tour captures actual Godot viewports
only when running with a display. The regression uses scripted Workbench
actions, keys and pointer input. It does not qualify physical input feel.

```sh
godot --rendering-driver opengl3 --path godot --script res://tests/test_workbench_wideworld.gd -- --retain-for-reopen
godot --headless --path godot --script res://tests/test_workbench_wideworld.gd -- --verify-reopen
```

**Observed.** On Windows 11, Ryzen 5 5600X and TITAN RTX at 1600 × 900,
the same Wave Flow start passed 92 checks per rendered run. Wisp climbed
from Y 66.22 to 58.91 in 32 steps. Scout passed the finish at step 210.
The Wisp body reported a matching Scout chassis RID at step 246 with zero
initial impulse. Subsequent samples reached a peak impulse magnitude of
59.64 and Wisp moved from X 410 to 424.52. This is a direct actor contact.
It establishes neither vehicle boarding nor coupled ObjectShard custody.

During 180 propulsion steps Runner advanced 56.22 cells. The initial
last-step-only work check failed. Sampling every available distinct physical
step showed positive wet forward work on 170 of 180 observations. At step
426 the throttle was 1, hull wet area 277.44, propulsor wetness 0 and force
0. The last sample remains a loss of propulsion. After the hopper edit the
native Sand count in [1336,340,192,99] rose from 0 to 1,284 in 80 physical
steps. A fresh process passed 17 checks including whole-document equality
and a 46.90-cell drive after loading the edited start. One retained save
had SHA-256 `55a6c75242c35653270cd815069b117c80a1b837b4b480b0808898a0e42ef61a`.

**Timing.** Alternating the existing display modes via process-local
`CYBERSAND_MATERIAL_PUBLICATION` on the same scene produced these readings.
Hz counts native ticks completed per wall second. Upload is the mean
elapsed call time observed during propulsion and can include waiting.
GPU utilisation before each process was 79–87 percent. These are loaded
desktop observations. There is no general 60 Hz or renderer superiority claim.

| Mode in run order | Scout Hz | Runner Hz | Spill Hz | Upload ms | Native tick ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| full | 49.43 | 33.93 | 35.21 | 18.91 | 6.91 |
| blit | 48.29 | 55.66 | 53.98 | 4.92 | 7.52 |
| blit | 48.93 | 57.12 | 55.67 | 4.87 | 7.11 |
| full | 48.11 | 33.69 | 54.47 | 18.87 | 7.24 |

The engine default remains unchanged. The tiled launcher is an optional
performance comparison. Earlier full-upload trials under other loads
reached only 17.65 Hz on OpenGL and 22.02 Hz on ANGLE during propulsion.
Track the completed native ticks alongside GPU and CPU timing. Neither
load, driver nor Water cost was isolated by those earlier runs.

**Paused readback.** A Windows headless rerun at
`1883911319ad62613b5636f8dcb9cf43cdf1948b` failed the two spill checks.
The instrumented follow-up saw the native World move from tick 507,
revision 5290 to tick 508, revision 5292 while the request was in flight.
The reader correctly invalidated the result. Pausing actor input does
not prove that the worker has published the last native tick. The test
now waits for both pause acknowledgements and matching snapshot and
worker ticks before requesting either window. It retains the full
19,008-cell check and does not retry a rejected capture. Two headless
runs with that test change passed all 68 checks each. Both returned
0 then 1,284 Sand cells. The production readback guard is unchanged.

## Shared Structures — Windows, 20 December 2026

**Current experimental desktop path.** In Workbench open Structures → Transfer
Quay · vehicles → Load, then Share actor space → Enable while paused. Play or
Step. Use Actors to switch between Wisp, Inlet Runner and Scout. The ordinary
first step supplies the native frontier. Restore start ends the lease. Saves
still reconstruct the authored start. The switch starts off. No new native API.

The existing prepared roster keeps the same World2D, session, RIDs and epoch.
The material owner replaces the bridge terrain and exclusively steps Rapier at
four 1/240 s segments per accepted 1/60 s turn. The actor bridge still samples
immutable occupants. The final sample alone drains commands. Pre-recomposition
native response and actor observations publish once. An invalid frontier holds.
The gravity setting is the Structures 156 cells/s² with the ordinary actor
profiles. Group membership and layering still require leaving the lease.
Ordinary native displaced volume and wet drive operate here. This interval
does not run the optional swept Water/wake policy. Unsupported equipment,
emitter and effect commands refuse. These limits matter when comparing scenes.

**Reproduction.** Base b7d7c185148e plus this checkpoint's scripts and tests.
Windows 11, Godot 4.7 stable 5b4e0cb0f, Rapier2D 0.35.2, native SHA-256
`da9ebcc6c89403a07cdf45cfb893c13473ec6658af5b84ba35afbe29809e5e14`.
Run Godot with `--headless --path godot --script res://tests/<name>.gd`,
isolated profiles, 150 s per test. Local assessment PixelBoats-20/integration.

* test_workbench_session_lifetime (life04, 58 checks) covers leases, failed
  edits and replacement. test_workbench_mechanical_shared (dry05, 19, extended to 24 in dry07 with held-owner and pending-layer refusals) covers
  one paused step, no second stepper, real Scout contact, 2,304 timber cells
  and a fresh return. First single-segment attempts held on translation
  4.0155 > 4 at interval 101. Four segments preserved the guard and found
  a nonzero contact at interval 105, solver step 419.
* test_workbench_mechanical_wet (wet04, 30) compares 120 neutral and 120
  powered turns each on stock and shared Water. Shared completed 960 segments
  with the same 256 timber cells. test_workbench_mechanical_shared_retirement
  (mixret02, 14) closes the scene inside contact, retains through query
  return and checks idempotent final release. test_workbench_mechanical_shared_exit
  (mixexit01, 7) released the shared viewport on ordinary scene exit.
* test_workbench_transfer_quay (quay05, 27) ran windowed at 1600 × 900,
  Compatibility, one native worker. Pilot Wisp up, drive the Runner, then
  drive the Scout. The same eight-cell body rode on the Scout for about 25
  cells after impact. The 64-cell control moved 0.008 cells in 95 drive ticks
  with near-total slip. The 576-cell overload (`-- --overload`, quay06)
  checks custody separately. Mobility failed under those larger loads.
  Rendered driving achieved 47.7 accepted Hz, with only 6 FPS displayed at
  pause. Retain this as a busy-scene performance shortfall.

## Reusable tracked fleet — Windows, 20 December 2026

**Experimental Workbench path.** In Actors choose PixelTanks. The original
Scout crawler uses sampled suspension. Twelve additional entries use virtual
tracks. Place one on the active canvas or choose Workyard, Step bank, Ascent,
Loose bed or Inlet crossing and confirm **Load course**. The resulting setup
uses ordinary Workbench edits, actor placement and liquid policy. No .pxt
state or separate machinery runtime is required. Controls for the selected
actor are on its catalogue tooltip. Travel kit is off initially. Set it
before loading a course or on the Actors → Physics page and apply tuning.
The model and travel setting are part of the authored start.

* A/D drive, S brake, H latch/release. Q/E change ride height. Space, U,
  Shift and T request pump, unweight, brace and terrain assist where supported.
* I/K, L/J and O/Y move the three tool axes. M works the tool, N dumps,
  G toggles support feet. V/B request a winch/anchor and X/Z adjust cable.
  A switch cannot add equipment to an unequipped chassis. An empty Bucket
  reading is distinct from an acknowledged transfer. Deposit the load before
  replacing the roster or capturing material. Ordinary close discards live state.
* The assembled rig borrows the same bridge, registered joints, body masks
  and actor leases as other Workbench models. Rapier bevels use conservative
  rectangular native masks. The roller wrap uses suspension and belt travel
  for display. No independent driven collision chain is implied.
* The exclusive worker samples up to 16 virtual chassis sections, each with
  a clipped 160 × 160 maximum support crop and at most 80 bounded line
  queries. Frames expire after use and are checked against the current
  sample. Suspension samples can support the machine on Sand. This route
  does not run the specialist distributed rut model.
* Only the first four roster positions can own a native bucket/blade.
  The post-step tool pose and identity determine the command. Physical steps
  wait for the matching receipt. A loaded bucket blocks replacement and
  flattening. The shared Structures lease reads terrain but deliberately
  leaves powered material transfer with the ordinary worker. Restore the
  start to return to digging. A changed capability requires a matching
  private evaluator library. Installing scripts over the old DLL is unsupported.

**Local evidence.** Source 6b896f50fe plus this checkpoint. Four handling
files imported from 2dc36d456aa91c66e44574057368c80427ca6abe. The dense track
study and .pxt persistence remain separate. The original Windows library
passed the 50-check sampled Scout and 147-check stock travel control. Private
Windows cross-build using LLVM-MinGW 20260826, unchanged Godot 4.7 and
Rapier2D as above. Windows 11 Ryzen 5 5600X, TITAN RTX, Compatibility.
Native SHA-256 `6a06747bdc8b411b7ff6fa81eb0c74b19281a3e51780ca7949ca08f484412faa`
for the initial fleet runs. The successor
`4fa778611d3f4af853a4eb8f70f391d34a5174cd3ea57691493d006021e01d60`
also fences diagnostic cargo across adapter reuse. These binaries are
isolated from the repository runtime.

Use the same command and evidence directory as the preceding section.
Tests use the test_workbench_ prefix. Desktop runs omit --headless and
use --resolution 1600x900 --rendering-method gl_compatibility.

* track_fleet (fleet02, -- --drive, 141 checks; fleet03 windowed,
  -- --drive --trial, 147). All twelve models drove and braked on the same
  platform. The first camera framing missed the machines. Explicit overview
  showed the articulated rigs in fleet04. The first shutdown passed an
  untyped empty array to the equipment adapter. This was corrected before
  the drive runs.
* track_course (bank02 windowed, 23). Centipede ran from x 84 to 328.2 on
  the stepped bank, then back to 130.9. 470 steps in 7.84 s out, 450 in
  7.48 s back. The shorter first reverse stopped partway down the slope.
* tracks_water (shore01, 37). Amphibian travelled 26.72 cells in 90 wet
  drive ticks with zero ground contacts. The beached control had zero
  propulsor thrust. tracks_sand (sand02, 28) compared real bearing contacts
  against the same height of hard terrain. One worker can own successive
  World generations, correcting an earlier invalid test assumption.
* tracked_terrain (terrain02, 29) includes occupied destination, cross-thread
  and loaded replacement refusals. track_tools (dig06 windowed, 75) verified
  the loaded mass change 0.9 → 1.7, actuator motion, feet, brake latch,
  32 collected and returned, and 3,024 Sand cells before and after.
  Early tests retained the bad extent and refused capture. The first lift
  exposed a key type mismatch. It returned only 16 grains and correctly
  refused replacement. The corrected input test retained the refusal check.

**Successor checks.** With the second DLL, catalogue (catalog4, 532),
quay07 (23), wet05 (30), fleet05 (141), shore02 (37) and sand03 (28)
passed. The scaled bucket also survived same-frame Pause/Play in
track_tools -- --pause-transfer (dig07, 68). track_recovery (rig02,
60 windowed) tested contact with real bay walls, tension, paying out,
fixed anchor, release and support stroke. The private build changes compiled
inputs. The repository checker correctly blocks both retained production
runtimes on source provenance. Keep this branch and evaluator experimental.
No production manifest or runtime is replaced.

## 5 implementation · mixed authored starts

**Current on the local desktop branch after 554eff6ba5, 2026-12-20.**
Pause, inspect under Configuration → Actors, apply tuning, then Duplicate
at X/Y. The new ID takes the authored angle, settings and controller, excluding
flight velocity. Checks cover saved and live footprints, owner identity and
capacity. Outrigger rigs expose support friction. Bucket and blade carriers
need one of the first four slots. Save start keeps the design and edits.
Live fractures and motion stay outside the authored start.

Before enabling mechanics, open Structures → Timber span… on a paused
single-plane canvas up to 1024 × 1024. Enter the beam's top left, width
24–72 and pier height 8–48. Preview, View on canvas, reopen and Place span.
One PAINT action builds a six-cell Wood beam one clear row above two four-cell
Wall piers. Share actor space, Enable, play to seat and pause to withdraw each
pier. Restore start for another run.

**Windows evidence.** Same tools and second private DLL as §4. Run the
scripts under godot/tests as above with a 150 s timeout. In one isolated
profile run test_workbench_mixed_document twice, adding -- --reopen only in
the second process. mixed01 passed 44 and 27 with rendered reopen. Pause
initially displayed a lagging tick. mixed02 waited for publication and observed
both clocks at 43, 168 segments, one 256-cell body from y=143 to 180.40.
After an incomplete panel edit failed to parse, actor_configuration passed
51, configuration_native 61, manipulation 78, equipment_extent 29, topology
19, interaction 100, capacity 4742 and test_workbench_tracked 52.

test_workbench_structure_authoring first read stale field text (span01),
then withdrew 96 cells but held on complete_body_roster (span02). A paused
wake had tried to observe a nonexistent actor step. Only real steps now
sample controllers. Paused removal validates the lease and publishes the
complete material cohort alone. span03 at 1280 × 720 passed 39 checks,
including Undo/Redo, withdrawal of 192 Wall cells, a 24.001-cell fall
and 288 Wood cells retained at tick 124 with the same crawler and feet.
test_workbench_mechanical_support passed 47 in the ordinary control.

## 6 implementation · Mixed yard

**Current local desktop delta after 9d3132684f, 2026-12-20.** Open
Configuration → Actors → Mixed yard or search Commands for the route.
Confirm replacement after saving. Each route creates ordinary editable
materials and registered bodies. A fresh Workbench also accepts one of
`--mixed-yard=deck`, `ferry`, `atlas`, `spillway` or `quay` with that prefix.
A diagnostic-only switch records up to 4,096 cross-actor solver contact
points per epoch after completed steps, reporting truncation. The suspension
instead measures bearing and applied reaction against the loaded hull RID.

Repeat with test_workbench_ followed by these names and .gd under the same
Windows profile as §5, one process per trial, 150 s per process. Rendered
uses Compatibility, headless supplies OS focus only.

* air_deck. Motor with W for half a second, switch to Wisp, tap W to ease
  the landing, switch back and motor. At 1.2× thrust relative slip reached
  4.56 cells (deck01). At the course's 0.8× setting deck02 observed a load
  impulse at step 92 and 101/101 supported ticks. deck03 passed 35 windowed.
* ferry. Let the platform settle, D onto the deck, H to latch. Pilot the
  platform and press W. ferry01 wrongly required sleeping pier impulses.
  ferry02 passed 38 windowed. ferry04 saw no drive while two graphical
  checks overlapped. The isolated ferry05 passed 43. The powered hull
  travelled 38.54 cells with Scout travelling 36.91. Before sailing,
  90/90 loaded ticks gave 701.81 downward impulse against 702 expected.
  Mean draft increased from 5.05 to 6.43 cells on matching Water inventory.
* lift_dock. On Atlas, G and H for feet and brake, M to grapple, K to lift,
  N to release. Early cases missed the barrel or trapped it between side
  stops. A raised open loading shelf passed 19 checks in atlas07 and 23 in
  atlas08 windowed. Atlas06 had a concurrent staging read error and is excluded.
* breach. Use Share actor space, Enable and Play. Pause, inspect the timber
  under the upper Water at (232,212), Split selected, resume. Paint Acid
  over the small timber in the separate left tray. The first unsupported
  shelves fell, the next two starts leaked. Narrowing the initial Water
  charge let the tank seat. breach04 observed zero downstream before the
  four-cell cut, two separating halves, then 223,469 of 285,600 Water
  quanta downstream with the total unchanged. Acid consumed another 205
  Wood. breach05 passed 43 windowed. No flotation claim in that shallow spill.
* mixed_yard passed 13 cancellation, install and pilot checks across these
  starts and Transfer Quay. These are individual physical interactions.
  The spillway is a breakable structural tank. The catalogue boat's own
  collision mask has no arbitrary editable hull-fracture contract.

## 7 implementation · player-authored courses

**Current local desktop delta after 9e86ec91f0, 2026-12-20.** Pause,
drag with PAINT → Select on Play, open Commands → Course → Edit checkpoints.
Set the actor or use the current pilot. Add takes the current selection.
Update retains geometry unless Use selection is pressed. Reorder and Save
start. The optional route_events field holds 1–16 ordered records, each with
a 1–40 character label, actor ID (0 means current), cell rectangle, action
and target. An invalid or missing reference refuses the edit. Clear the
affected reference before retiring an actor. Routes are data, never scripts.

Mark advances progress. Pause, Pilot another and Release pilot use ordinary
controls after the completed step, with an explicit hold on refusal. Pilot
has the same effect on the selected controller as manual handoff. Arrive
together pauses on joint entry when both named actors are inside. This
tests position, independent of how they reached the area. The pilot must
be outside first on the preceding accepted step, or the pair must not yet
be together. Manipulation, missing pose identity and skipped steps disarm
entry. Reset while paused clears receipts without moving the cast. A new
owner, including reload, starts at zero. Hide the overlay without losing
progress. Restore start to restore the physical level.

Try Mixed yard → Harbour relay (`--mixed-yard=relay`). Let the platform
settle, drive D across the gap, tap H about ten cells before deck centre
and release D. Once the helm transfers, motor W to the east pier.

**Same desktop profile as §6.** test_workbench_route_codec passed 105 checks
on setup, generated, baseline and layered starts. test_workbench_goal retained
66 checks. test_workbench_course_authoring passed 18 at 1280 × 720 after
widening the selector (edit03). The first two relay trials found the previous
image generation still displayed at installation. The course now binds
session and epoch at install and generation on the first authenticated
completed pose. relay03 lost Scout yet the single-actor finish counted.
The new Together action avoids that false success. Rendered relay05 passed
12 checks with trigger steps 164, 259, 447. Scout ended at (329.32,268.16),
ferry at (335.90,287.13). Headless relay06 with -- --miss left Scout on
the bottom at y=378.98, ferry x=394.20 and progress 2/3. No automatic
attachment or rescue is performed.

## Phase 8 • Desktop pacing and interest, 20 December 2026

**Current on the candidate after 1dd6d83cfd.** Run
`python tools/ci/run_workbench_interoperability.py --list`. Supply
`--project <prepared godot> --godot <4.7 editor> --source-revision <commit> --output <new folder>`
with `--quick`, `--cases saves controls scope` or `--graphical --cases pace window`.
Run after import against one staged project. The runner adds argument variants
and cross-process checks to the ordinary desktop script suite. It rejects
diagnostic errors on either stream and records the executable, both libraries,
scripts and declared source identity. A supplied revision label alone is
insufficient provenance. Allow the Godot window to keep focus for the drive.
For streaming prepare data once using `--headless --path <prepared godot>
--script res://tests/bake_workbench_frontier.gd` in a writable project
copy without a frontier subdirectory. The bake checks the 32 file pairs.
`--cases streaming` includes both packed readers and an ordinary generation pass.

Use **Tools & settings → Details → Simulation** while paused. Select
**Whole canvas** (default), **Visible**, **Visible + border** (independent
X and Y margins of 0–8192 cells per side), or **Buffered tiles** and
**Apply area**. The latter rounds out to the 64×64 scheduler grid with
one spare block on each side, recentring only after crossing the interior
or resizing. See [interest and re-entry](../systems/world-storage-and-interest-region.md).
The worker selects one contiguous area. Its union includes the old and
new rigid-mask envelopes plus 64 cells. Distant actors can therefore
cancel much of the saving. Unloaded source cores retain pending activity.
Neighbour writes, tools, external sources and Rapier can still act. Regions
return without catching up omitted ticks. No change to the Water solvers.
The area is transient and resets on installation. Apply Whole before
retained patches, voyage capture or Structures. Persistent areas and
scientific fixtures retain their own rules.

Structures now preserves a requested pool on opening. Inherit means no
new override. It keeps an already constructed pool and does not promise
an automatic reconfiguration. Responsive shared play allows two catch-up
turns per process frame. Additional callback opportunities are skipped
before admission. Paused Step, headless and other play routes are unaffected.
Uncheck for full catch-up. Keep all four contact segments, installed terrain
validation and external observation checks. The narrower local input envelope
does not publish or amend external control observations.

**Windows evidence.** Same private native DLL as phase 4. Under
PixelBoats-20, suite08d passed 18 cases including a save and fresh-process
digest comparison. Runner unit checks passed 8/8. The first graphical suite
lost stock D input (zero accepted commands), retained in suite08b.
Windowed single-window suite08c at 1600×900 passed both 240-turn windows
per arm. Stock drive reached 59.96 Hz and 59.96 FPS. With Structures the
rate was 58.51 Hz and 31.21 FPS. The 1-worker full catch-up drive in
integration/pace06 achieved 43.5 Hz and 5.4 FPS. The pre-optimisation
pause, worker and overload results remain adverse evidence. The two arms
differ in physics segmentation and mechanical ownership. There is no
claim of exact trajectories or a general 60 FPS shared result.

### Window and terrain sources

**Windows experiment, 20 December 2026.** The four-patch 512² paused
sequence passed 120 headless and 140 rendered checks (scope01/02).
All 384 Sand cells survived. Excluded patches retained identical indices,
including on individual X or Y expansion and return from a pan.
The first Scout fixture inherited a follow camera instead of an upper-left
view. adr02 did not establish coverage. Using an explicit free-camera start,
adr04–07 drove the Scout over the same wall on 1024² for 240 measured
intervals after 30 warm-up turns, with 131,072 distant and 2,400 nearby
Sand cells. The 240×135 view excludes Scout. Its initial 320×256 request
expanded to 512×320 for the body and followed its movement. Zoom out,
restore zoom, switch to Whole, enable Structures and refuse narrowing again.

| Order | Native mean / p95 ms | Actor Hz | Draw FPS | Scout Δx |
|---|---|---|---|---|
| Whole | 5.15 / 6.28 | 59.97 | 59.97 | 161.65 |
| Buffered tiles | 1.01 / 1.35 | 59.97 | 59.97 | 161.65 |
| Buffered tiles | 0.91 / 1.28 | 59.96 | 59.96 | 161.65 |
| Whole | 4.90 / 6.33 | 59.96 | 59.96 | 161.65 |

Native milliseconds measure elapsed work per tick, not OS CPU occupancy.
Both narrow arms held the remote source box exactly. The full arms
processed its avalanche. This is an explicit gameplay tradeoff.

**Ridgeline proof of concept.** Launch Workbench with one argument after
the engine separator. `--frontier=procedural` generates ahead.
`--frontier=canvas` seeks within one prepared canvas. `--frontier=tiles`
reads independent files. `--frontier=whole` requests the complete prepared
canvas regardless of camera. These files are authored rectangle data,
not a live-state checkpoint. Pan or use the arrows. Ahead ± is an independent
0–1024 cell content margin. P runs the same World. Finish, then Flatten to
capture the current material plane before editing, placing actors or saving.
An edit or capture stops the producer, including future unvisited tiles.
Closing or replacing does not finish a partial tile. A new canvas retires
delivery. The save guard avoids silently saving an empty starting map.

The actor-free 4096×512 strip has 32 pages. The producer thread handles one
128×512 page at a time, with no scene or simulation access. The worker
checks generation, owner, session and tile uniqueness. It validates at most
192 disjoint rectangles and 8,192 addressed cells, checks prior occupancy
and uses the normal zero-radius emitter. A turn has up to four 512-cell
slices with a soft 1.8 ms start budget. Resident pages remain editable.
There is no eviction, infinite domain or motion across separate Worlds.

**Evidence** in integration/frontland01 and write01 includes structural
checks over five seeds and a native 8,192-cell trial with two occupied and
ten protected addresses. Bake01 compared all pages. Rendered front02–05
all produced the same exact paused material plane
`3df392eede60056eb6e343169f159286250210f2e6a2256944bca62dd2d1d1a6`.
The original one-slice live traversal took 6.79 s. Rendered front09–11 at
1600×900 with the revised budget traversed all eight districts. Procedural,
tiles and single-canvas sources took 2.35, 2.43 and 2.42 s over 140, 145
and 144 ticks. Mean producer work per page was 114, 396 and 383 µs.
Mean owner construction work was 5.90, 5.56 and 5.55 ms per page. All
three verified exact static cells and 1,440 grains after motion. Live hashes
differed because delivery and the time of each local fall depend on pacing.
No deterministic cross-source live replay is claimed. No evidence here
that this inexpensive generator benefits from file access.

### Extending the terrain producer

**Current format CSF2.** The bake and runtime share
`workbench_frontier_format.gd`. A page is little-endian int32 magic,
content version, seed, page index, width, height, count and payload word
count, followed by ordered absolute x,y,width,height,material runs. A
32-byte SHA-256 of the header and payload detects accidental corruption.
A packed map starts with one uint32 absolute offset per page. Decode only
the requested bounded span. The checksum supplies integrity, not publisher
identity. Re-bake earlier unversioned assets. Do not encode objects or
executable scripts in these files.

1. Register launch key, title, provider and demand policy in
   `workbench_frontier_source.gd::PROFILES`. Bind the provider inside `produce`.
   Return the requested index, ordered disjoint runs, payload digest, byte
   count and producer microseconds. Keep file access or calculation on the
   producer. Use absolute shared boundary samples so page order cannot
   create seams. Increment the content version when changing the generator.
2. Keep one pending request and one outstanding packet. Main may publish
   another only after a complete receipt. Only the exclusive desktop worker
   can call `workbench_frontier_writer.gd`. It checks generation, instance,
   applied native session, alignment, counts, material allowlist and
   old occupancy. Build support before releasing loose material.
3. Preserve a partial receipt on cancellation. Do not replay its prefix.
   A future concurrent editor must protect intentional erasures and
   changed cells **before** admission. Today an edit retires the stream.
   An actor-capable successor needs predictive loading and explicit closed
   boundaries before admitting travel through an unbuilt tile.
4. Re-run the format, landscape, writer and four-source checks. Include
   out-of-order edges, partial and stale requests, a cold file path and a
   running route with an independent census. Report CPU per producer and
   owner turn separately from total arrival latency, tick progression and
   presentation gaps. Never assume a small procedural generator represents
   a detailed STRATA generator.

The CSF2 bake in integration/bake02 compared every page. The format gate
checks truncation and individual byte corruption, wrong identity, incomplete
runs, trailing data, the single-mailbox limit, early Stop and stale generation.

## 9 implementation · Workspace and Studio, Windows 20 December 2026

**Current here.** From the shared Workbench press Ctrl+K → Find controls
(or type `?` then a search). Enter reveals the real field or opens its editor.
Search for simulation area, support friction or Water. Selecting a route
does not apply the setting. Inspect the field value, units where defined,
bounds, choice count, current availability and apply guidance. Commands
remain separate. A staged field can differ from the applied physics. Bindings
expire with the editor or World. Free-form input is never indexed. The list
reflects the mounted editors, with routes into lazy panels. Open a panel
before looking for its context-dependent fields. It is not an exhaustive
catalogue of hidden implementation constants or every unmounted variant.

Workspace → Visible tools toggles Camera tools, System shortcuts, Performance,
Boat controls, Boat landmarks and Pilot instruments. Save interface preferences
explicitly to keep a layout. Old v1 preferences without a hidden list show all
groups. Stop, Commands and the shelf recovery remain. Canvas or Ctrl+Shift+F1
temporarily folds the layout. Ctrl+F1 toggles the shelf. Studio's tool rail,
material filter, A/B swatches, layer locks, rulers and ledger read the
existing editor. Rulers use the active plane's transform. At narrow widths
switch between Tools and Palette. Hide Studio returns both margins. Hover
vessel measurements for full telemetry. The shared Water Lab shortcut opens
the solver tab while piloting. F9 keeps equipment and laboratory detail.

**Compact toolbar, Windows, 26 December 2026.** On a narrow toolbar relative
to the selected font, Stop / Cancel, Commands, Compose and Flight & Wind Lab
read Stop, Find, Scene and Flight Lab. Test uses Return in the same space.
Maps, Test copy and Breakable stay on the toolbar. Resizing or changing the
theme updates the captions without changing font size or focus order.

At `0966d7f8dc` a third row clipped Controls and the World in both Actors
& sources and Tools & settings at 1280×720, Compact, 150%. With the caption
change in `workbench_workspace_layout.gd` and `workbench_test_play.gd`,
`python tools/material_render/gate.py OUT 8` passed all 361 checks on the
paused inlet (Godot 4.7, Vulkan Forward+, TITAN RTX, native DLL
`4f3611d2ffa5`, Auto workers, 200 s timeout). The two captures show a
1240×180 World starting at y 529 and 531 respectively, with all 91
pointer targets clear in each. This audit runs in the editor.

**Local evidence.** Windows private DLL `4fa778611d3f`, Godot 4.7 Compatibility,
TITAN RTX. In `PixelBoats-20/integration`, ui01 clipped 15 quick controls
at 1280×720 and 150%. After separating instruments from wrapped controls,
ui02 passed 361 checks across 1280×720 and 1600×900, 100 and 150%, classic
and compact. Pointer routing and viewport captures were included. index01
passed 64 checks with 346 fields and routes on the paused inlet. First lookup
took 5.65 ms once. rulers01 and studio09 passed 74 and 67 checks including
960×640 and 1920×1080. Run `res://tests/test_workbench_workspace_audit.gd`
graphically with CYBERSAND_PIXELBOATS_OUTPUT pointing to a new folder.
The serial runner group `phase9` covers the nonvisual checks. The previous
test treating Ctrl+Shift+F1 as unbound first failed. The new chord now has
text-focus, restoration and preference coverage (professional03, 219 checks).
These are Windows results, with no browser or production runtime claim.

### Producer retirement · integration note

Finish drains the current slice asynchronously. Wait for closure before
Flatten. No new production starts during the drain. A manual edit may leave
a partial page. `records` contains complete pages including a matching final
acknowledgement that races with stop. `terminal_receipt` preserves an incomplete
or unconfirmed close separately without retaining the command buffer. Never
replay a partial prefix blindly. A retained settings or actor replacement
stops streaming but still requires Flatten before Save. An acknowledged new
map discards the old stream. Earlier code could clear this safeguard while
keeping terrain in memory. The paused procedural test now applies settings,
checks refusal of Save and compares all cells after Flatten. It also exercises
a missing page, a delayed stop and terminal receipt ordering.

### Rendered Ridgeline repeat with CSF2

TITAN RTX, Compatibility OpenGL, 1600×900, local branch after 90bad3f1f1.
The desktop writer and CSF2 format matched that commit. Repeat with
`--script res://tests/test_workbench_frontier.gd -- --frontier=procedural --live`
then substitute `canvas` and `tiles`. Rows are single traversals with 32
pages per source. Producer and installer are separate elapsed timers per
page. These are not measurements of exclusive CPU cycles.

| Capture | Mode | Producer mean µs | Writer mean ms | Wall s | Native ticks | Frame p95 ms |
|---|---|---:|---:|---:|---:|---:|
| front12 | generated | 161 | 7.03 | 2.72 | 162 | 16.77 |
| front13 | canvas | 435 | 6.10 | 2.37 | 141 | 16.78 |
| front14 | tiles | 466 | 5.81 | 2.48 | 147 | 16.82 |

All three passed 62 checks apiece. Counts matched for every material. Live
digests differed as Sand moved for different tick counts. Compare bytes at
the paused boundary. In these small samples installation takes substantially
longer than obtaining the runs. Reserve separate producer time for richer
generation. For throughput, measure native submission and the cost of
revalidating each slice before changing the page format.

## 10 implementation · map authoring, Windows 20 December 2026

The newer ACAC [Fieldwork](https://github.com/techrote/ACAC/tree/c7eb60ab7b6652914b4eb440caec95cb4b33ff36/research/2026-12-20-three-canvas-masterpieces/fieldwork-trio),
[Terraces](https://github.com/techrote/ACAC/tree/c7eb60ab7b6652914b4eb440caec95cb4b33ff36/research/2026-12-20-three-canvas-masterpieces/strata-terraces)
and [Matter Engine](https://github.com/techrote/ACAC/tree/2f3b1bb600cff42500a9a354756a610b37209a22/research/2026-12-20-three-canvas-masterpieces/matter-engine)
inform the split between visual composition, native material identity and
successful navigation. The following checks use this Workbench's own maps.

* Open Brass Heron Aviary with Ctrl+K or `--aviary`. This is a four-plane
  editable STRATA scene. D alone drops the Acrobat below the broken arch.
  Hold Space at the brass inlay to reach the turquoise bank. The finish checks
  actual pilot positions. In Studio choose Play only to temporarily hide
  scenery, then Show layers to restore the previous view. Inspection keeps
  camera, authored visibility, locks, composition and selection. Restore
  layers before editing. Play is the only plane with collision.
* In a decorative layer select a region, Copy then choose Paste, Flip H/V,
  Rotate or Repeat. The overlay caches the transformed stamp. Red indicates
  invalid bounds. Up to 16,384 cells including Empty must fit. Skip Empty
  leaves the backing intact. No implicit fallback from a Play-only tool to a
  decorative brush. Play and decorative clipboards and undo stacks stay separate.
* In Art batches → Collaborate → Proposal, Inspect operations compares the
  original, predicted and ordered native changes. Frame an operation or
  jump to a cell. A partial ledger has no new approval authority. Switching
  to a decorative plane or to Structures blocks Play proposals.
* Pause and use Test play on a supported authored start. A separate
  Workbench process opens the authored data in a disposable profile. Close
  it or use Return to editor. Changes are discarded, with no write-back.
  The paused editor retains history, tools, layer and camera. Only the
  bounded authored record and its identity cross this boundary. No runtime
  motion or live material phase is copied. The desktop project and its
  codecs must be present. An unconfirmed shutdown can leave a private
  scratch profile. A forced ANGLE guest hung during layered preparation.
  Cause unconfirmed. The tested guest uses OpenGL.
* For a later material arrangement, pause with visible unlocked Play and
  choose **Save material study**. A fresh name includes the acknowledged
  native tick. The existing capture lease finishes without adopting the
  result. Use **Show last study name**, then Paint & save → Load start.
  The study stores Play material IDs, authored actor starts and any STRATA
  document. It omits charge, quantity, heat, live poses and other dynamic
  state. Structures, carried cargo and unsupported inventories can refuse.
  Save location can be hidden and recalled through Commands.

**Results.** Local 90bad3f1f1 plus authoring delta on the private fleet DLL.
Use `--cases authoring` with the serial runner. For windowed Test play use
`--script res://tests/test_workbench_test_play.gd -- --visible-return-test`.
In the isolated Windows profile, play05 passed 34 including a drawn Windows
guest, return and early cancellation. play06 passed 30 headless including
editor shutdown. study01 passed 67 including cancellation, stale-name refusal
and ordinary and layered native readback. stamps01 passed 33 including exact
rotation, undo, transparency and rejected bounds. inspect03 passed 82 with
zero provider requests. 108 protected cells stayed intact. Stop after 4,096
of 20,000 requested changes left the next cell (116,70) uncredited. The first
serial-count assertion was inaccurate because cancelling an idle provider
increments that count. Dispatch is measured separately now.

avi02 passed 51 and avire02 passed 35 in another process, both drawn.
Both measured Play SHA-256
`3d76db8b880e4797fc98dd4e5cf92d18372c8ca00bc9a3d85db15eb5c9619408`.
The miss ended at (485.35,387.77). Space from x383.73 reached the finish at
step 184 twice and ended at (517.35,284.43). These runs qualify this
crossing. They do not establish new player success rates.

## Wideworld and Ridgeline • integrated desktop candidate, 20 December 2026

From `5321e80330` plus this change. Same private Windows DLL as the fleet
test. Ryzen 5600X, TITAN RTX, Godot 4.7 OpenGL Compatibility at 1600×900,
default worker request. Repeat with `--cases showcase streaming track-refusal`
in the serial runner. Allow 300 s per process. For rendered Wideworld use
the test command in §12, then add `--wideworld-buffered` to the test args.
For interactive play put either `--wideworld` or `--wideworld-buffered` after
the engine separator. Only the latter requests tiles with a 256×128 border.
Hover **Area** for current information. Open it to adjust the scope, then
pause and Apply area. A single rectangle includes the actors. Visiting the
east with a western Scout can approach full cost. Retained terrain changes
rebind the scope to the acknowledged generation. New loads start at Whole.
The Ready log now records the installed generation before renderer adoption.
A tracked read failure retains response identity, reports the missing terrain
and discards force rows. No motion credit follows a missing crop.

* Rendered wide12tiles passed 105 including a retained pilot replacement.
  Scout and Runner progressed 186 and 180 native ticks at 59.71 and 59.65 Hz.
  Their end areas were 3648×512 and 4160×512. Runner advanced 42.37 cells,
  and 1,272 Sand cells reached the spill crop. The earlier whole run took
  about 50 Hz during the drive and 60 Hz at sea. These single runs establish
  playability only. The later runner measures wall gaps between frames.
* In locks01, 91 checks, opening both amber gates retained initial Water
  occupancy. Highwater kept draining while visiting Beacon, where a 1088×512
  camera request expanded to 3712×512. At Prism the complete 44,000-cell
  crop held its digest from ticks 57 to 227. Return advanced the number of
  Water cells below the gate from 1,565 to 3,436 by tick 324. These are
  sampled material IDs. No fractional mass or causality claim. The short
  two-gate window dipped to 44.6 Hz. This is not a sustained 60 Hz guarantee.
* The [ACAC compact diptych](https://github.com/techrote/ACAC/tree/59ac35da9fa8a7c44f0792b47ba2a65772970fef/research/2026-12-20-three-canvas-masterpieces/supermaterial-diptych)
  adds a useful paired exercise for Studio. Save the live authored start,
  run and pause, then **Save material study** at the displayed tick.
  Compare the stored arrangement at the same framing. A visible change can
  persist while memory signals or actor motion have no such guarantee.
  These external examples were reviewed separately from the local fixtures.

### Signal Reach independent interest

Experimental on the local Windows branch from Studio20b `b4b230d48a7e`.
The registered Whole and `--wideworld-buffered` routes retain their behaviour.
Use `--wideworld-signal` for Buffered tiles ±256 horizontal and ±128 vertical
plus Signal Reach. Add `--signal-tight` for zero extra margin. Tiles still
grow by one 64-cell block before rounding out, and only move on escape or resize.
While paused, **Basin** toggles full-height x in [3136,4416). **Area…** changes
the camera scope and both margins. Applying Whole clears Basin. A fresh start
resets both. Retaining the terrain rebinds the scope to its new generation.

Read the strip beside Basin from west to east. Mint covers the camera,
blue outlines Signal Reach, amber includes the actor covers and dark areas
pause cellular sources. Hover for coverage. Each valid proxy keeps its own
swept cover with 64 cells of padding. Invalid or excessive covers and
unsupported settings select Whole with a reason. The worker publishes the
requested rectangle, effective list, envelope, union cell count and fallback.
Only the native applied bitmap describes the last completed tick.
See [selection and persistence](../systems/world-storage-and-interest-region.md).

Repeat the rendered `test_workbench_wideworld.gd` comparison at 1600 × 900,
Compatibility with blit and fresh profiles. Keep the original 186 Scout
and 180 propulsion steps. Require exact physical step, x, horizontal thrust,
throttle, wetness, wet area and work against Studio20b Whole A and D.
Check water at pilot switch and departure. Inspect `signal.json` for
applied coverage on accepted ticks, frame intervals, submitted frames
and physical pacing. `--signal-jump` visits the east and returns under
continuous throttle after samples 45 and 105. The separate
`test_workbench_signal_gap.gd` releases a Highwater spill and
`test_workbench_signal_wake.gd` compares a reverse pulse to idle across
x=3712 with Whole, basin and clipped coverage. The wake check samples
material occupancy per Step. Its wall time is unsuitable for pacing claims.
The retained Studio20b stage and earlier numbers above remain historical.

### Ridgeline, Wideworld and GEN006 time debt on re-entry

The [persistent Areas controller](../systems/persistent-area-residency.md)
pays debt by stepping separate complete Worlds. It credits each actual
interval once against its owning checkpoint. On this DLL the concurrency
test passed 72 checks. A advanced 4→14 while B reached 1 with 13 ticks owed.
The background and foreground clock tests passed 1,524 and 346 checks.
Reproduce with `--headless --path godot --script res://tests/test_persistent_area_prefetch_concurrency.gd`
and the companion `test_persistent_area_background_clock.gd` and
`test_persistent_area_clock.gd` scripts. Evidence in integration/genp12,
genb12 and genc12.

A buffered source in the same World resumes without replaying elapsed ticks.
Cross-boundary effects, actor motion and due interaction deadlines share the
one clock. Extra region ticks could repeat interactions or change neighbors.
Never charge time to unavailable geometry or restore a material study as a
native continuation. A future independent canvas loader needs full checkpoint,
clock and save admission through the existing persistent owner.

Ridgeline uses the predictive preparation principle at the page boundary.
`workbench_frontier_interest.gd` selects visible gaps first, then nearest
margins with motion as tie-breaker. Fractional edge cells count. Only private
producer values outside the new demand may be discarded before offer.
A reversal never retracts a submitted page. Stop waits for the owner's
receipt. The worker alone credits installation. Geometry stays resident.
Tests cover a reversal before offer, partial writes on retirement, a retained
settings change and byte-identical paused material from four launch profiles.
The selection algorithm shares no Area graph, mutable World or cache handle.

## Signal Reach • Main PC evidence, 20 December 2026

Experimental only, branch `codex/signal-reach20`, implementation and player
`32318f3e84f1df435c978179e30368e924d3ef1a` on Studio20b
`b4b230d48a7e647563d528963d7965839d2e4c19`. No defaults changed.
The private DLL SHA-256 is
`bb12e591b0b9165c4e39fa64730ff8ff81bb2c64d6cfe5f30ad55eebf9a7fe4d`.
The Windows ZIP SHA-256 is
`c9ab01571c90cfa5ed180ef1c7da3c02a852fdc6e4350485143205cbdc405687`.
Verified 585 build inputs against Git and 4,239 extracted files including the
pin. LLVM MinGW 20260826 x64, Godot 4.7 stable 5b4e0cb0f, Rapier2D 0.35.2.
Main PC Windows 11 Ryzen 5600X and TITAN RTX driver 581.80. OpenGL
Compatibility, 1600 × 900, blit, default worker request 0 and capacity hint 6.
Each run received an isolated profile and the full eight-stop Workbench tour.
Allow 300 seconds per case. No production library refresh. Repository
production provenance fails on both platforms by design for this private build.

### Reproduction and scoring

Re-extracted Studio20b and ran Whole, current Buffer, then its original
external 3328 border fixture. Each matched both respective archived traces
(A/D, B/C, E/F). To repeat on the new extracted evaluator run

```text
python -B run-signal.py A=whole B=buffer C=border D=basin E=tight F=tight G=whole H=tight J=whole K=tight L=jump M=wholeJump gap
python -B run-signal.py wakewholeN wakewholeP wakebasinN wakebasinP wakeclipN wakeclipP
```

A/G/J Whole and E/F/H/K tight include the alternating G/H/J/K pair.
Per-mode medians of per-run measurements follow. Buffer, 3328 and
Basin256 are single controls. The physical step and all six quantities
at steps 247–426 were compared exactly in each run to the archived Whole
trace. Applied native Hz uses 186 and 180 successive completion intervals
ending at ticks 238 and 426. FPS uses drawn frame deltas over each timed
leg. Frame gaps are process intervals, not monitor scanout. Native cost
uses the worker's simulation call timestamps. The published snapshot rate
can lag by one step. It is also recorded in the receipts.

| Area | Leg | Accepted Hz | Drawn FPS | Frame p95 / p99 ms | Native ms | Eligible cells | Mean scanned |
|---|---|---:|---:|---:|---:|---:|---:|
| Whole | Scout | 49.23 | 59.73 | 19.68 / 32.71 | 7.98 | 4194304 | 9357 |
| Whole | Runner | 59.28 | 60.00 | 18.09 / 33.94 | 6.31 | 4194304 | 10696 |
| Buffer ±256 | Scout | 59.48 | 60.06 | 17.92 / 19.74 | 4.05 | 1867776–1900544 | 453 |
| Buffer ±256 | Runner | 59.93 | 60.02 | 17.52 / 18.13 | 5.03 | 2129920 | 1792 |
| Buffer ±3328 | Scout | 59.05 | 59.97 | 17.96 / 33.03 | 5.82 | 2260992 | 453 |
| Buffer ±3328 | Runner | 58.70 | 60.03 | 17.64 / 19.64 | 6.66 | 3833856 | 1900 |
| Basin ±256 | Scout | 59.35 | 59.68 | 18.03 / 20.55 | 5.42 | 1343488 | 453 |
| Basin ±256 | Runner | 59.30 | 60.03 | 18.05 / 20.34 | 5.60 | 950272 | 1792 |
| Basin ±0 | Scout | 59.95 | 60.00 | 17.39 / 17.95 | 5.38 | 1212416 | 453 |
| Basin ±0 | Runner | 59.56 | 60.00 | 17.50 / 18.41 | 5.44 | 819200 | 1792 |

Eligible cells count source blocks including dormant terrain. Scanned is the
native visited-cell counter and excludes other work such as Water strip
processing. Regions do not promise proportional savings. No performance
case fell back to Whole. In the separate 98-check spill test, applying
32-cell Fine cores deliberately chose Whole and displayed the reason.
Reinstating 64-cell cores restored the split. Both survived an accepted Step.

**Behaviour.** Tight had 180/180 matches in all four runs, as did Basin256,
3328 and both jump runs. Runner travelled 56.223876953125 cells. Whole and
tight at pilot change (step 238) had wetness 0.073203 and wet area 125.4054.
Before thrust (step 246) these were 0.994771 and 148.9180. Current Buffer
was already different at step 238, then 0 and 144.7370 before thrust,
0/180 matches starting at 247 and 45.17333984375 cells. Jumping away and
back at steps 291 and 351 kept Runner piloted. Native source coverage
included the Orrery at ticks 293–352. Both banks stayed included throughout.

**Gap.** All tight Scout ticks used only [0,1088) and [3136,4416) in x,
full height. The 2,048-cell gap had no scheduled sources. A 176 × 250
Highwater crop including a moving spill kept the same digest from ticks 38
to 111, while the Reach brush sampler regained 149 empty cells. On re-entry
the Highwater lower witness rose from 864 Water cells to 2,921 at tick 208.
Edge writes within the normal rule radius remain possible.

**Performance limitation.** Tight ranged from 59.64 to 59.98 accepted Hz
on Scout and 58.94 to 59.95 on Runner. Run K had a 33.62 ms Runner frame
p99. No timed tight native call exceeded 9.06 ms. In F the 40.7 ms completion
interval ending at native tick 247 included only 5.4 ms inside simulation.
Separate foundation-counter runs with the identical boat trace recorded
40 Scout holds waiting for the native sample on Whole, then one and two
on tight. Runner had one and zero in those tight runs. The remaining constraint
is frame and sample handoff pacing. No single cause for all stalls or
guaranteed sustained 60 Hz is established.

**Wake.** After a shared Whole lead-in, 220 neutral steps and 72 reverse
or neutral steps, pause and compare the frontier at tick 293 plus 224
accepted Steps. Inspect the 176 × 96 material mask at (3584,288).
Under Whole the powered-minus-idle difference first reaches x=3712
at tick 382, x=3720 at 390 and x=3744 at 407. The camera alone ends at
3712. With Basin the camera edge is interior to the union. Both powered and
idle matched their respective Whole occupancy strips and recorded Runner
values at all 225 observations. With coverage clipped there, both strips
first differ from Whole at tick 294. Recorded Runner state first differs
at 380 powered and 383 idle. The powered-minus-idle signal reaches 3711 at
376 but never reaches 3712 through tick 517. This is Water occupancy, with
no claim of identical hidden fill, flux or later behaviour.

The complete native WaveFlow suite passed 36/36 on local WSL Linux.
`make build/test_wave_flow && ./build/test_wave_flow` used the same native
inputs as Windows. Documentation and M11 checks passed. All nine focused
Workbench retrieval queries hit their canonical route at rank one.
No interactive DevRig session was connected, so results apply only to Main.

For the secondary rendered regression use
`python tools/ci/run_workbench_interoperability.py --graphical --cases ferry relay relay-miss window`
with the extracted Godot executable, project, empty output, source revision
and a 300 s per-case timeout. On Harbour Relay the same Scout moved from
x=268.1225 to 329.3183 while the hull reached 335.9006 at step 447.
Missing the brake left the Scout overboard (y=378.98) and progress at two
despite the hull reaching x=394.20. Separately, the boarded Scout recorded
deck support on 90/90 final ticks and cleared the pier. The pier control
had 0/90 deck ticks. During sailing the hull and load advanced 38.54 and
36.91 cells respectively. These are secondary controls on the ordinary
Workbench route, independent of the Wideworld timing comparison.

### Phase 3 Windows player • 20 December 2026

**Local experimental result.** The player uses source
`98ee97bcd5059fd0ad70d9fd207aeb2cf5deb50c`, tree
`802022e2ce5a571e316c5a95a1e830b4d935868a`, Godot 4.7 stable
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` and Rapier2D 0.35.2.
On Main (Windows 11, Ryzen 5 5600X, TITAN RTX, 581.80) the extracted
Compatibility player uses these SHA-256 identities.

| Item | SHA-256 |
| --- | --- |
| Phase3-98ee97bcd505.zip | `c3391ee24f27d67431f25b40642cc3d8249e86973fddfa23b9159f4a96195c51` |
| pin.json | `ec6a6f517d0e15cc65f3ff5e442678065c165c6b5d0f68a4581ff55b2b4750aa` |
| Godot executable | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Private native DLL | `bb12e591b0b9165c4e39fa64730ff8ff81bb2c64d6cfe5f30ad55eebf9a7fe4d` |
| Rapier2D DLL | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |

The archive, extracted player and manifest agree for 4,246 files.
Source comparison included 2,007 Godot scripts, scenes, shaders, extension
descriptors and project files. All 585 archived native inputs match this
tree after normalizing line endings. The DLL is reused from the private
Signal Reach build. No compiled implementation, solver, region margin,
timing budget, movement policy or default was changed in this pass.
The production native provenance gate remains separate. The retained
repository Windows and Linux libraries have the same compiled-source
discrepancies recorded at Signal Reach. This player cannot qualify them.

Use the `Phase3-Ownership20` evidence kit with Python 3 on Windows.
`python -B Replay/replay.py ownership` runs the five focused rendered
cases on the extracted player. Use `interop` for the full graphical
runner, `recovery` for the supplemental cases and `signal` for the
separate comparison. Each invocation writes fresh profiles and receipts.
The repository equivalent of the full suite is

```powershell
python -B tools/ci/run_workbench_interoperability.py --graphical --cases all --godot "$player/Godot_v4.7-stable_win64.exe" --project "$player/godot" --source-revision 98ee97bcd5059fd0ad70d9fd207aeb2cf5deb50c --timeout 360 --output "$fresh"
```

The supplemental set (`extra4`) passed 44 cases, 26 rendered and 18 headless,
with 240 s or 600 s limits per process and isolated profiles. The lease
matrix recorded actual thread joins at one and four workers for all 1–16
segment choices. GEN006 retained its independent capture, publication,
timeout and recovery protocols. Its owner timed out at 30,022 ms, with a
paused live copy until reconciliation. Both cold and retained paths reopened
in fresh processes. These are scripted checks. The three paused-Step
protocol fixtures alone do not establish successful display.

**Signal Reach.** Run `python -B run-signal.py A=whole B=tight C=tight D=whole E=wholeJump F=jump gap`
from the player (blit, 1600 × 900, 300 s per case). All six traces matched
the archived Studio20b Whole reference at each physical step 247–426
on x, thrust, throttle, wetness, wet area and work. Both handoff states
matched. The observed asynchronous native publication serial need not coincide
with the physical step. Travel was 56.223876953125 cells. No scored fallback.
Both camera jumps at steps 291 and 351 occurred during thrust. All nine gap
readbacks matched the previous build by digest. In particular the Highwater
lower crop remained at 864 Water cells at ticks 38 and 111, then reached
2,921 at 208. The deliberate Fine-core refusal fell back to Whole and regular
cores restored two regions.

| Window | Accepted Hz | Drawn FPS | Process gap p95 / p99 ms | Native mean ms |
| --- | ---: | ---: | ---: | ---: |
| Whole Scout | 49.34 | 59.33 | 19.64 / 21.55 | 8.10 |
| Whole Runner | 59.31 | 59.85 | 17.89 / 25.88 | 6.29 |
| Tight Scout | 59.16 | 59.67 | 17.79 / 25.64 | 5.46 |
| Tight Runner | 59.99 | 60.00 | 17.62 / 18.13 | 5.46 |
| Whole Runner with jump | 59.29 | 59.79 | 18.03 / 31.56 | 6.34 |
| Tight Runner with jump | 59.32 | 60.00 | 17.60 / 20.82 | 6.01 |

These medians use the same completion windows defined above. The Tight
jump alone measured 57.90 accepted Hz over the 60 completion intervals
ending at ticks 291–350. The 34.82 ms interval ending at 323 included
7.23 ms of native simulation. In separate matching observer runs Whole
Scout held 37 times for a native sample and Tight once. The main process
averaged 4.44 and 4.22 ms respectively, including material work of 3.28
and 3.17 ms. The measurement does not allocate all time between calls to
a single cause. The supplied earlier DevRig Tight rates of 52.7 and 52.8 Hz,
about 48 Hz during the jump, are historical only. No DevRig repeat or new
stage attribution there. Sustained 60 Hz remains unproven.

**Shared ownership.** All 69 graphical Workbench cases in `suite4` passed.
Together with the supplemental group, the kit indexes 113 raw case logs
(95 graphical, 18 headless). Individual counts include large format tests.
They are not independent observations of gameplay quality.

* Generation 2 was installed. The withheld receipt was for 3. Native 4
  arrived with the texture of 3. Neither packet advanced the accepted
  serial (251). Recovery adopted a fresh start. The actor preparation
  refusal without a commit preserved the previous live owner.
* Both ordinary callback variants recovered after refusals. Even when the
  physical counter advanced, Step acknowledgement did not. The two-Scout
  shared refusal reached raw actor and native tick 3, but publication,
  presentation and Step remained at 2. Four of eight executed segments
  were credited. A retained Copy selection had previously queued work
  on that held owner. Now both UI and direct submission refuse, the editor
  remains idle and Restore supplies a new 16-cell capture.
* Confirmation and immediate cancel stopped held W thrust until release
  and a fresh press. On the ferry the loaded Scout recorded deck support
  on 90/90 ticks versus 0/90 on the pier. The mixed document reopened in
  a different process with SHA-256
  `6dc0e5c412964172590d7f4b721059f7a13b00ea39d4d49f14ad39fc6a06bd43`.
* On the first build `1edbc1601ed7` retirement and Test Play had harness
  errors. The latter required `--visible-return-test` in a window. The stock
  fleet also failed four vehicles with no record of command acceptance.
  That cause is unresolved. Both subsequent stock runs with command receipts
  passed with 72 accepted and zero rejected per vehicle. No drive tuning.
  `fae1d8585961` also blocked a fresh document after a fault. The complete
  replacement case passed after distinguishing it from retained edits.

**Pacing comparison and limits.** The 1600 × 900 Transfer Quay driving
window in the full suite measured 59.95 native Hz / 59.95 FPS stock and
59.88 native Hz / 38.67 FPS shared. Repeat the `pace` subset, graphical,
using the same runner on fresh extractions of Signal Reach and Phase 3,
six-worker capacity, two turns per draw limit, responsive play, 240 turns
with 240 or 960 Rapier steps per window. Previous → candidate then candidate
→ previous gave these averages across two driving windows per build and arm.

| Build and arm | Accepted Hz | Drawn FPS | Main ms | Mechanical interval ms | Native ms | Publication ms |
|---|---:|---:|---:|---:|---:|---:|
| 32318f3e84f1 ordinary | 59.96 | 59.96 | 3.77 | — | 3.22 | 0.44 |
| 98ee97bcd505 ordinary | 59.95 | 59.95 | 3.79 | — | 3.21 | 0.44 |
| 32318f3e84f1 shared | 59.81 | 46.97 | 12.29 | 10.33 | 2.94 | 0.42 |
| 98ee97bcd505 shared | 59.68 | 43.30 | 12.64 | 10.60 | 3.00 | 0.90 |

The raw C/D pair is retained. The previous-build D shared window lost
focus and keyboard admission before the drive (214 → 214 commands).
C2/D2 repeated both halves. A/B/C2/D2 each admitted all 240 drive commands.
Travel was 150.04 cells ordinary and 118.99 shared on both builds. The
shared interval covers material advance up to the publication call and
includes native work. Publication on the candidate includes actor response
acceptance, previously timed outside it. The columns overlap and the shift
in instrumentation prevents attributing the full delta to new overhead.
Shared FPS ranged from 38.69 to 47.92 in the candidate repeats. Lower
presentation throughput remains visible. Two pairs cannot establish a
repeatable regression size.

**Hands-on.** From the extracted player on Main, 02 showed the held peer
and preserved timber. End mechanics / Restore start then Restore start /
Structures off brought back both Scouts. Play yielded four contacts on
the pilot. On 03 the capacity refusal paused with both stamps visible.
Tools & settings → Restore start recovered Midge and the stamps. Step moved
the piles once, Play continued the fall, then Reset selected recovered
Midge at the finite boundary. The translucent Structures panel partly
obscures the status. 01 opened paused with Scout, the boat and Wisp.
Foreground changed during the next interaction. Remaining 01 evidence
and routes 04–07 are scripted. No owner acceptance or deployment.


### Phase 4 instance pilot • 21 December 2026

Local opt-in follow-up `2910fea6cbefc83718d6bd0ab3b79d1c6ae2ce9e`
branched separately after the Phase 3 evidence commit. The native,
Rapier and Godot identities are unchanged from Phase 3. Only the
Workbench selector and a test changed under godot/. The Windows
Phase4-2910fea6cbef.zip SHA-256 is
`80abca1e1de1319e5e0550b71fbe3659c009012c44d3407052f79a3ebd1571b7`.
The extracted player matched its 4,238-file package. The flags for
both launchers opened the ordinary three-actor quay with
`--headless --quit-after 240 --max-fps 60`. No visual qualification.

On the extracted player run Godot headless with isolated profiles,
blit publication and `--script res://tests/test_workbench_instance_pilot.gd`.
Adding `-- --pilot-by-instance` passed 21 checks. The control passed 5.
With the option enabled the lifetime and tracked scripts passed 58 and
52 checks. Each process exited normally without a per-case timeout.
Under D for 54 physical turns, #4 moved from x 598.00 to 603.21 and #2
stayed at 464.00. D held across handoff could not command #2. A new
press drove #2 to 484.03. After removing #2, row 3 selected #4.
See Phase4-Pilots20/checked. This is a limited pilot selector experiment.
It does not establish general actor composition or rendered ergonomics.

### Phase 4 Windows player • 21 December 2026

**Current local desktop scope.** Branch `codex/phase4-pilots20` at
`e76729b199cb220f1a38381a5414fc3c4f1ea87e`, archive
`Phase4-e76729b199cb.zip` SHA-256
`703caf215a68812299d8957eb484ee3598b01e220b09c41210b18da98d44bda9`.
The previous player remains separate. All 4,242 files matched the archive,
including 2,009 Godot source inputs. The 585 native inputs still match
the private build used in Phase 3. Same Windows 11, Ryzen 5 5600X, TITAN RTX,
Godot 4.7 Compatibility, six-worker capacity, Rapier2D 0.35.2 and hashes
as above. No production runtime publication or Web result.

Phase4-Pilots20/Completion contains the binding, Replay, rendered and
extras folders and Review.html. On the extracted project run the
interoperability runner with `--graphical --timeout 360 --cases phase3
phase4 mixed-yard mixed-document mixed-reopen structure-authoring ferry
relay relay-miss pace` using the exact source above. All 40 passed
(1,871 checks). Composition, its fresh reader and topology separately
passed 207, 17 and 19 graphical checks (600 s paired, 240 s topology).
The paired save used the same profile in independent processes. All 12
virtual machines drove and braked in both configurations. The new
capacity case admitted 16 sections and refused 17 before replacement.

The rendered pilot test switched #4 then #2. The former advanced from
598.00 to 603.21 while #2 held 464.00. #2 reached 484.03 after rearming.
Removing either peer preserved Observer when appropriate. Bucket exchange
returned 32 Sand cells and the measured bucket mass went from 0.90 to 1.70
and back. Final readback matched the initial 3,024. An earlier experiment
test found two stray UI samples after switching away mid-Pump. Freezing the
history on transfer stopped them. Development also caught two test parse
errors. The final test runs through the shared tool harness.

C–F reran the pace group with By instance on, off, off, on. The 240-step
drive windows all admitted 240 commands. Both lists covered 150.036 cells
in ordinary play and 118.988 with shared Structures. Native and actor
drive rates were 59.95–59.96 Hz ordinary and 59.49–60.13 Hz shared.
Draw rates were 59.95–59.96 and 50.07–59.17 FPS respectively. The first
full suite's shared drive drew 40.70 FPS. B stock failed with no focus,
zero commands and zero displacement. Its receipt is excluded from C–F.
No universal rendering target is claimed.

Separate hands-on work at 1600 × 900 confirmed #2 → #4 → Observer, the
independent inspection ring and the paused state. The Scouts rolled
together after Wisp landed. Short key taps alone did not verify powered
travel. The Observer caption clips and the boat strip still advertises
boat inputs to a tank pilot. These are UI follow-ups.
