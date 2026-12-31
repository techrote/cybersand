---
title: Shared Workbench actor composition
status: Current
document-kind: contract
scope: WB-ACTOR-COMPOSE-002R continuous-play manipulation, configurable physical capacity, independent producers and authored composition
canonical-for: [workbench-actor-composition, workbench-actor-control]
last-reviewed: 2026-12-31
related-documents: [physical-actor-rigs.md, actor-rigs.md, physical-free-flight.md, ../architecture/shared-workbench-authoring-data.md, ../architecture/data-ownership-and-lifetimes.md, ../operations/workbench-actor-composition.md]
---

# Shared Workbench actor composition

## Deckwalker handling in Shared Workbench

The optional [Deckwalker start](../operations/deckwalker.md) selects **one**
Afterimage instance by persistent actor ID. Other Acrobats and old documents
keep their original motor. No inventory is required for running, jumping,
rolling, gliding or climbing. Vehicle and Cableworks rigs keep their own
mechanics when piloted.

Open **Deckwalker** with **Ctrl+Shift+D**. The Handling column shows the
chosen bank, key assignments and an ideal, before-drag estimate. **Run**
controls speed, acceleration, reversal, coasting and steering. **Jump & view**
controls launch, release cut, descent, edge grace, buffering and Follow lead.
The [bank schema](../../godot/scripts/deckwalker_handling.gd) owns the
displayed ranges and steps. **Stock** resets only the current bank.
**Original** selects the retained controller tuning. **Backslash** switches
Arcade and Physical during play. Both banks and the selected profile travel
in the authored start. Changes to the current runner's tuning apply immediately,
while spawn, kit and health require **Apply + restart**. Save the start to keep
the changes across launches.

The [Acrobat controller](../../godot/scripts/player_acrobat_controller.gd)
works in support-relative velocities and applies a bounded change of speed
through the whole assembly's mass. Existing motor and contact limits remain
in force. Launch speed scales with the square root of gravity, subject to the
impulse cap. The held jump gives the full arc. Early release shortens the
rise. Near the floor, a falling actor can buffer a jump until confirmed
support instead of spending a double jump. A deliberate drop cancels edge
grace. Hard landings bend the actual hips and ankles. The tuned gyro raises
stiffness and damping together so the actor can stand up under a mounted tool.
Changing banks preserves physical momentum, button history and spent moves.
Follow uses a smoothed lead capped at 19% of the view per axis. Free camera,
manual focus and Overview keep their existing owners.

**Keys** exchanges bindings if the chosen key is already used. Arrows remain
movement aliases. The first standard pad uses the left stick for movement,
A/B/X for jump, slide and brake, the right stick for equipment aim, and
the triggers for primary and alternate use. D-pad left cycles heads, right
interacts, down drops and up recovers. Mouse buttons stay with Workbench.
Slash defaults to alternate use. A standalone Alt tap fires on release,
so losing focus while Alt is held can cancel it. The ordinary owner queues
short action edges and clears leases on focus, pause and pilot changes.
A held action must be released before rearming.

### Windows checks on 30 December 2026

These development measurements used the local Deckwalker delta over
`0b342617ca71eee854cc71a6dcbde1565f27f0a5`, Godot 4.7 stable `5b4e0cb0f`,
Rapier 0.35.2 and Windows x64. The tested Acrobat controller SHA-256 was
`513245655de5d99ed364f979a3a939f90c301db252b0476627af2e7c9193fe6e`.
The [headless handling check](../../godot/tests/test_deckwalker_handling.gd)
passed 54 assertions using real assembly contacts and 60 Hz steps. The
three-tick tap and held launch started from rest on the same level floor.

| Bank | Speed at 100 ms (cells/s) | Reversal (ticks) | Coast (cells) | Tap / held rise (cells) |
| --- | ---: | ---: | ---: | ---: |
| Arcade | 104.87 | 4 | 5.55 | 9.55 / 28.45 |
| Physical | 48.81 | 6 | 8.59 | 10.54 / 20.64 |
| Original | 47.31 | 11 | 15.11 | 9.66 / 19.11 |

The [input](../../godot/tests/test_deckwalker_input.gd) and
[authoring](../../godot/tests/test_deckwalker_authoring.gd) tests used an
isolated profile on a TITAN RTX with Vulkan 1.4.312 and native library SHA-256
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
Run each with Godot's `--path godot --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1280x720 --quit-after 3600 --script res://tests/test_deckwalker_input.gd -- --pilot-by-instance --desk --lighting --independent-simulation --yard-workers=6`,
substituting the second script for authoring. Set `CYBERSAND_PIXELBOATS_OUTPUT`
to a separate evidence directory per run to include capture assertions.

The two-Acrobat input test passed 61 checks, including a sub-step jump tap,
rebound use, returning from text focus, handoff, a held trigger across pause,
the Alt release guard, recovery of the same item and a live bank swap.
An earlier pointer angle yielded a body-occluded refusal. Aiming into open
air produced an accepted Water Lance receipt with 52 cells changed and
99.3 charge. The receipt records the cost even after passive recharge.
The authoring test passed 21 checks including a narrow 660-pixel window,
applied speed and staged spawn edits. These are short in-process controls.
Pad events used synthetic input on a spare device index. Physical gamepad
coverage and subjective owner preference remain open.

## Industry handling

An authored `deckwalker.industry` block opts the same Afterimage runner into
[physical handling](../../godot/scripts/industry_grip.gd). The Equipment Lab
opens with **Ctrl+Shift+E**. Its **Handling** page sets reach, arm force,
lifting and hauling limits, wet traction, shock threshold and three separate
switches for grip, assistance and tool damage. Apply the start to install the
changes. Legacy Deckwalker starts omit this block and retain their controls.

| During Industry play | Control |
| --- | --- |
| Grip a loose assembly or dropped head | Aim and hold **G** (optionally **L**) or press and hold the right stick |
| Push, pull or position | Walk toward or away from the load. Up and Down raise and lower light loads |
| Brace | Hold Grip and Slide. Release Grip to let go. Release Slide before trying to roll |
| Recover a head | Move it close and press Attach (**U** by default). Proximity and clearance still apply |
| Step and mantle | Stride toward low rubble. Hold Up and toward a higher lip. Release Grip first |
| Supply | **R** or left-stick press requests a refill. **0** deposits Water |
| Machines | Interact (**I**), **J** place, **K** recover, **H** repair, **7** load and **8** unload |

Hand and machine keys take precedence over editor shortcuts while the
enrolled runner is playing. Pausing, losing focus or handing off to a nearby
Cableworks pilot cancels the hand. A held key must return to neutral.
A short equipment pulse and a held grip both use ordinary issued actor
commands. Grip takes a boolean. A producer cannot specify a body ID,
target point or impulse.

The hand probes the live physics space within the rig's existing 24-ray
budget. Aim has priority. A mint ring marks a nearby candidate and an amber
one a load above the hauling limit. The probe must reach the exposed surface
of an active loose ObjectShard or the runner's own released head. Fixed
mounts, other actors and the current support are ineligible. A successful
catch preserves the body and local contact. Each active turn rechecks
identity, line of sight, reach and mass. A split, obstruction or excess
stretch can end the grip. Releasing leaves momentum with the actual body.

At stock settings the hand reaches 16 cells. A balanced lift handles up to
18 mass units. Heavier shapes through 320 receive a pull at the touched
point and can tip or resist the available force. The force cap is 4,200.
When the load exceeds the lifting limit, brace while walking to trade speed
for up to seven times the arm force horizontally. This requires real bearing.
The load, carrier and bearing contact share the impulse, including a reaction
on dynamic supports. A held head touching the load cannot count as footing. Weight and available arm force limit travel. Carrying
a processor head has more effect than carrying a material tool.
Arcade softens the head penalty and wet traction loss. Fresh native equipment
observations supply Water contact and active conveyor strips. Conveyor
velocity enters the same support-relative motor as moving decks.

The assist buffers grip input for up to eight accepted turns, raises a
dropped head toward mount range and gives short physical lifts at nearby
walkable edges. The low step limit is 4.25 cells. Above that, up to 17.5
cells, the player has to request a mantle. A low ceiling or fast fall
can refuse the catch. The solver still decides whether the body clears
the lip. Switching off assist retains the ordinary Deckwalker mantle.

A shock needs actual Rapier contact and absorbed relative speed after a
completed step. The default threshold is 128 cells/s. A hard contact can
jam a mounted head for up to 1.5 seconds. Bracing cushions it. Tool shock
can be disabled independently of the runner's health settings. The copied
`grip` observation includes the nearby candidate, held body kind and ID,
mass, bracing, wet state, refusal, impulses and last impact. Traversal
reports `ledge_height`, `recovery` and belt support identity. Contacts,
jams and active inputs are transient.

### Windows checks on 31 December 2026

Development checks used the Industry worktree based on
`cca90f792582099047a5809de7c142fdd81883b1` through local integration of
`cd11ce5beb3d777a`, with grip source SHA-256
`55390e4bc81b5c93f6556dfb19274c914bc9adcc7e41724faa2bb736fb1e324e`.
Windows x64, Godot 4.7 stable `5b4e0cb0f`, Rapier 0.35.2 and native library
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`
were used for these in-process checks. The [district test](../../godot/tests/test_industry_grip_district.gd)
ran in Vulkan Forward+ on a TITAN RTX at 1440 by 900 with
`--max-fps 60 --path godot --quit-after 9800 --script res://tests/test_industry_grip_district.gd -- --map=industry --pilot-by-instance --desk --lighting --independent-simulation --yard-workers=6`.
It verified pickup range, a live transfer to the nearby cable rig, return,
bracing and pause. The short run sampled 51 turn intervals with median
16.69 ms and 95th percentile 31.73 ms. This includes frame pacing.

Use the same flags without `--map=industry`, with `--headless --max-fps 144`
and the respective test script for [load transfer](../../godot/tests/test_industry_grip.gd),
[wet steps and shock](../../godot/tests/test_industry_grip_contact.gd),
[reversed conveyor and disabled damage](../../godot/tests/test_industry_grip_belt.gd)
and [equipment identity, settings and input](../../godot/tests/test_industry_grip_input.gd).
The Equipment Lab uses a native Water wash to dissolve the rock salt collar
of a timber spool near the runner. It is heavy enough to survive ordinary
small-fragment shedding. Hold Grip and Slide, then walk to push or pull it.
Use `--map=equipment-lab` in the district test for this separate case.
The Vulkan run with the revised grip source SHA-256
`79d49996e6c9048d12892c927a99a538dfec2298eebdd0ff879477419a0038db`
passed 13 checks. A braced push moved the 170-unit body 3.79 cells in 22
requested turns. Earlier unbraced trials gripped the load but did little to
move it against friction. A subsequent trial exposed false support from
the head resting against the load. The carrier now checks the feet and
chassis for support while keeping tool collisions active.

These are short controls. Real gamepad ergonomics and arbitrary rotating
shards still need hands-on evaluation.

## Pressure flight roster

[Pressure District](../operations/pressure.md) adds optional flight orders to existing actors. Open **Rules →
Flyers** to enrol up to eight placed craft by instance ID. The supported
vertical-launch family comprises the eight Workbench flyers from Midge
through Scooper and the PixelFlyers thrust models Wisp and Helix. Each
keeps its own hull, mass and controls. Runway aircraft remain available
through their ordinary controls. Each chosen actor needs enabled Human or
Passive control. Remove it from the flight roster before reassigning its
controller or replacing the actor.

The default limits are three flights and two simultaneous autopilots.
Authors may set one to eight flights and zero to that many autopilots.
The whole Workbench continues to have one direct human pilot. A departure
reserves a flight slot until nine consecutive supported slow turns after
a landing order or unpowered descent. The roster counts active orders
and descents. Parked objects moved by outside forces are still physical.
Clear nine cells above each hull before launch. The departure check uses
the current physical space and covers the width of the rotated hull.

| Control | Effect |
| --- | --- |
| **Pilot** | Take the ordinary pilot lease on this actor. On Midge, W lifts, A/D rotate, C levels and Ctrl brakes. The Pilot tooltip lists the chosen model's controls. |
| **Lift / Hold** | Rise up to 28 cells or brake to hold the current location. |
| **Move** | Click a point within 192 cells of the craft in the presented world. Right click, Escape or loss of focus cancels targeting. |
| **Follow** | Steer toward a position above the runner. Other orders leave the runner free to travel. |
| **Home / Land** | Approach the starting pad and descend, or descend here. Check the actual touchdown location when the route is obstructed. |
| **Runner** | Return direct control to Afterimage. Grave accent or pad Y also returns from a flyer. With no free autopilot, the released craft falls under gravity until touchdown. |

In play, number keys keep the original flyer order for enrolled models.
Choose a particular instance from the flight strip if there are two of a kind.
An absent model cannot replace a live actor through this shortcut. When
driving the runner, 7 and 8 retain the Industry stock operations.

The [flight roster](../../godot/scripts/pressure_fleet.gd) resolves each
actor in the installed session. Direct control goes through `pilot_instance`.
Each independent flight submits a three-turn policy lease from a newly
issued observation. [Local guidance](../../godot/scripts/pressure_fleet_guidance.gd)
uses observed speed, attitude and the model's actual actuator profile.
On the owning thread it casts cached thin sections from the offset hull
centre up, down and toward a lateral target, at most 32 cells beyond the
section's radius. Two optional displaced casts look for a nearby bypass.
These are local estimates with a banking margin. The actual rig still
resolves collisions. An unreachable order retains its target and reports
why the craft is waiting. Midge banks to translate. Side jets, hoverboards and thrust-axis
aircraft receive their own inputs. There is no route planner. A wall or
overhang can stop a flight. Switching, landing and recovery keep the
existing Rapier body and the rest of the world in place.

The Pressure **View** pin selects a presentation follow instance. Only
a fresh matching pose can move that camera. The pin changes neither the
inspector selection nor the pilot or policy generations. A missing pose
holds the view. Losing the hull, leaving follow mode or resetting clears
the pin. Only the runner or a directly piloted or guided flight can
activate a relay. See the [flight guide](../operations/pressure.md#flight).

An authored stock of zero on Midge permits unlimited recovery. Positive
stock counts hulls including the first. A normal landing costs nothing.
Accepted hits and hard landings can disable a vehicle. A disabled vehicle
loses propulsion and one finite hull. With supply remaining, it can recover
on the ground over 60 supported turns. This restores flight availability.
Material loss, fuel use and payload spending stay with their original owners.
An unrecoverable body outside the map or an exhausted pad requires restoring
the authored start. Save records pad identities, model, stock and limits.
Current orders, flight damage and spending remain transient.

### Dispensers on a live Structures turn

Pilot **Midge** and use **Q** to dispense Acid on the left or **E** for
Lava on the right. **Kestrel** uses Q/E for side thrust and **S** for
Gunpowder behind its hull. Fly clear of the deck first. On the larger
Cartographer and Observatory, Q/E dispense Water and Lava respectively.
The pilot strip names the active controls and reports insertion or refusal.
These are the original model ports. They draw no hull stock or runner ammo.

The [Pressure adapter](../../godot/scripts/pressure_fleet_emitter.gd)
retains only dispenser requests from an enrolled, directly piloted body in
the final segment sample. The existing cadence is one opportunity per six
turns, up to three nozzles. At the joined boundary, a pause, expired lease,
generation change or handoff invalidates the request. The owner checks the
sampled port and target against the actual rig, deduplicates nozzles and
matches the proxy range and equipment frame. The existing
[Workbench emitter](../../godot/scripts/workbench_emitter.gd) checks the
native path and destination before the exclusive owner can insert anything.
The ordinary Structures refusal still applies to unrelated emitters and
optional thruster Fire. Autopilots cannot dispense material.

### Flight checks on 31 December 2026

The Windows x64 headless run used the local Pressure changes over
`e6a943e55435cf7659248796541b3f285b1549b6`. Godot 4.7 stable
`5b4e0cb0f` reported Rapier 0.35.2. The native DLL SHA-256 was
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
The flight roster script SHA-256 was
`ed17d8646a5c46c2cbe9cd6f01435620b9ee3bbf1158de979c94b3937a92f0f1`.
Use a fresh profile for each script and run Godot with
`--headless --path godot --quit-after 16000 --script res://tests/test_pressure_fleet.gd -- --pilot-by-instance --desk --lighting`.
The 61 checks covered clearance under a partial overhang, bank and braking,
home and local landing, resume with a stale packet, free Midge service,
exhausted Kestrel stock and real Wisp lift. Damage cases called the fleet
damage boundary directly. The flight tests alone cannot establish projectile
contact.

With `test_pressure_fleet_pilot.gd`, 79 checks covered the ordinary cast,
rapid handovers, release through a popup and focus loss, a two-hull Needle
and a restart with a single manual slot. The submitted viewport click
targeted (383,237) with zero paint presses. The existing
`test_industry_hud.gd` also passed 77 checks without a Pressure start.
With `test_pressure_fleet_district.gd`, append
`--map=pressure --independent-simulation --yard-workers=6` to the user
arguments. All 28 checks passed in the shared district. Two independent
pilots flew beside a manually controlled Kestrel. All four body RIDs
survived the transfer back to the runner. Across 63 joined turn intervals,
the median was 21.15 ms and p95 was 28.97 ms in this local run. These
intervals include the district and host scheduling. They establish neither
an isolated guidance cost nor sustained 60 Hz. Physical gamepad operation
and visual quality require separate checks.

On the same platform, the dispenser follow-up over
`7867ec4809ded9baed034119a2cd9aca24e2ed37` used adapter SHA-256
`505a66e6ffe6049bd13be904ac71a52e5226d818cc8f900b9bb51dbc7a5763ca`.
Run `test_pressure_fleet_utility.gd` with the first command's flags and
again appending `--independent-simulation --yard-workers=6`. Both runs
passed 50 checks, including removal and restoration of the flight roster.
At actor tick 24 a wall blocked Acid at (355,286)
while Lava entered (363,286). After lift, Acid entered (355,271) at
tick 84. Kestrel dropped Gunpowder at (482,279) at tick 132. Negative
cases modified copies of the accepted packet before admission. No test
inserted cells directly. The pre-existing `test_workbench_input.gd`
also passed all 26 checks with no user arguments.

## Implementation and scope

**WB-ACTOR-COMPOSE-002R Draft/HOLD candidate for [#737](https://github.com/techrote/cybersand/issues/737).**
The accepted [#683](https://github.com/techrote/cybersand/pull/683) supplies the
59-model catalogue, independent controllers, existing live Brush/Eraser and
prepared composition owner. The owner's 22 November follow-up authorizes paused
whole-assembly placement, live physical grabbing and expanded configurable
capacity. This candidate extends those retained owners. It does not promote
ordinary defaults, certify owner-machine performance or replace the scientific
apparatus.

The [owner procedure](../operations/workbench-actor-composition.md) explains the
unified Configuration window and three sandbox examples. Source ownership is divided as
follows:

| Source | Responsibility |
|---|---|
| [`workbench_actor_catalog.gd`](../../godot/scripts/workbench_actor_catalog.gd) | Copied capability and prepared-topology catalogue; model, controller, equipment and aggregate-capacity admission |
| [`workbench_setup.gd`](../../godot/scripts/workbench_setup.gd) | Authored model identity, spawn, options, optional control extension and named example |
| [`shared_workbench.gd`](../../godot/scripts/shared_workbench.gd), [`workbench_actor_panel.gd`](../../godot/scripts/workbench_actor_panel.gd) | Separate inspected actor and human pilot, explicit handoff, lazy panel, authoring transactions and policy UI |
| [`physical_actor_session.gd`](../../godot/scripts/physical_actor_session.gd) | Existing actor ownership, per-actor sequence/generation, issued observations, leases, takeover and bounded scheduling |
| [`workbench_actor_control.gd`](../../godot/scripts/workbench_actor_control.gd) | Value-only deterministic decision adapter; no World, node, RID, paint pointer or physics ownership |
| [`workbench_reactive_policy.gd`](../../godot/scripts/workbench_reactive_policy.gd) | Narrow reuse of Thunderbowl's pure local steering helper for compatible physical policy-fixture actors |
| [`workbench_physics_bridge.gd`](../../godot/scripts/workbench_physics_bridge.gd) | Actor-to-part-to-native-mask mapping and copied coupling samples in the existing Rapier space |
| [`workbench_actor_manipulator.gd`](../../godot/scripts/workbench_actor_manipulator.gd) | Session-bound per-part picking, bounded point forces, copied whole-assembly transforms and safe release |
| [`workbench_actor_interaction.gd`](../../godot/scripts/workbench_actor_interaction.gd) | Exclusive canvas mode, global gesture release, preview, snapping and single prepared placement commit |
| [`workbench_sandbox_capacity.gd`](../../godot/scripts/workbench_sandbox_capacity.gd) | Versioned logical/body/proxy admission and finite engineering bounds |
| [`workbench_actor_sandbox.gd`](../../godot/scripts/workbench_actor_sandbox.gd) | Living Mixed Workshop, configurable Barrel Crowd and Mechanical Chaos authored examples |
| [`main.gd`](../../godot/scripts/main.gd), [`simulation_worker.gd`](../../godot/scripts/simulation_worker.gd) | Existing main-thread physics/native-worker boundary, atomic body/equipment samples, prepared adoption and lifecycle |

The catalogue has 59 model identities: eight existing authored flyers, the
passive barrel, 46 physical catalogue models including five SetP player rigs,
and four 4LY assisted-flight profiles. Definitions are returned as new copied
values. Equipment preparation occurs once; its permanent chassis participates
in bounds and capacity checks even when the starting item is None.

The [dated local capacity record](../audits/2026-11-22-workbench-actor-sandbox/capacity/README.md)
binds its exact component source, native binary, 13 real population cases,
original failures and platform limitations. Final integrated, graphical and
packaged Windows runs carry separate exact-source receipts; a component matrix
is not relabeled as execution of a later UI or packaging revision.

## Capabilities and composition limits

| Family | Examples | Controller admission | Equipment and physical limits |
|---|---|---|---|
| Existing Workbench flyers | The retained eight fleet definitions, including Midge and Kestrel | Human, scripted local feedback, policy, passive | Existing compound hulls, flyer controls and emitters; no ACT-005 mount |
| Ground, hover, survey and excavation | Runner, Crawler, Scout, Scrabbler, Ripper, Digger | Human, existing scripted feedback, policy, passive | Prepared articulated bodies and compatible ACT-005 equipment; actual movement remains model-specific |
| Flight, jumping and climbing | Skimmer, Copter, Pouncer, Walljumper, Clamberer, Swinger | Human, existing scripted feedback, policy, passive | Existing flight, contact, grip and rope mechanisms; local feedback does not promise a route through arbitrary terrain |
| Utility, hybrid and articulated machinery | Winchbug, Magpie, Monowheel, Inchworm, Tandem, Tricopter, Heavylift and the remaining physical models | Human, existing scripted feedback, policy, passive | Existing mechanisms, bounded actions and resource rules; no virtual Thunderbowl combat |
| SetP player movement | Stuntbuggy, Trialsbike, Acrobat, Arcadelander, Jetbarrel | Human, existing scripted player feedback, policy, passive | Reuses player controllers and real Rapier shapes; round wheels retain their documented conservative square native masks |
| 4LY assisted flight | Trainer, Hauler, Drifter, Dart | Human, goal-relative scripted teacher, policy, passive | Existing single-chassis velocity controller, two-axis movement action only; no equipment mount or mass/inertia overrides |
| Passive bodies | Reference barrel | Passive only | One physical body; no autonomous drive, policy or usable mount |

The registry reports each model's mechanisms and original limitations. Admission
does not add abilities to a model: a ground rig does not gain flight, a flyer
does not gain a usable mount, and a passive barrel does not acquire a motor.

Old starts and ordinary new-world defaults retain **eight logical actors** and
**64 actual response bodies / 64 native occupancy proxies**. The optional
versioned `sandbox_capacity` dictionary independently admits numeric
`logical_limit`, `body_limit` and `proxy_limit` values from 1 through **4096**.
The supported per-actor prepared topology remains **eight parts**. These are
separate budgets; a barrel costs its one actual body/proxy, while a multipart
machine costs all its prepared parts, joints and proxy shapes. A flyer can reserve several rectangular proxies for one
response body. Each physical part has its own response owner; several proxies
for a compound hull do not duplicate its inertia or impulse authority. Equipment
remains a reserved part after release. Dropping it never creates free capacity.

The 4096 ceiling bounds allocated native response/observation workspaces and
identity-indexed cancellation tables. Native occupancy identities remain within
their unsigned 16-bit representation; copied response IDs remain exactly
representable. It is an allocation/engineering ceiling, **not a qualification
claim for 4096 running actors**. The real native/Rapier matrix exercises 16/32/64
across passive, mixed and articulated populations, with higher-count experiments
reported separately. No FPS threshold deletes actors, disables controllers or
reduces fidelity. A capacity Apply is an explicit prepared-owner transaction and
cannot reduce a budget below the actual composition. Native registries and
response scratch admit the same bounded maximum, so UI admission is not a
cosmetic increase in logical slots.

Validation rejects an unknown or changed definition, unsupported source or item,
out-of-canvas prepared hull, malformed option, excess slot/part/proxy count or
invalid native policy before adoption. Failed preparation retains the old applied
authored document and coupled session, with a refusal in Workbench status. It
does not silently remove bad actors from a valued map.

## Ownership and lifecycle

The native simulation worker remains the exclusive owner of cellular materials.
The existing main-thread physical session and Rapier bridge own bodies and joints.
NPCs add no simulation world, polling thread or native worker. A provisional
physical space used during a fallible authoring transaction is the existing
prepared-owner mechanism: it is held frozen, verified and adopted only after
the matching native preparation succeeds. It is not a second running gameplay
authority.

The inspected actor is independent of the human pilot. Selecting a body, focusing
the camera on it, opening its observations or painting beside it does not change
its producer. Only the pilot receives ordinary human gameplay input. Other human
source actors have no active pilot and receive no fresh human drive. Scripted
and policy-fixture actors continue on their own schedules regardless of panel
visibility or inspection selection.

In ordinary Paint mode, **Brush**, **Eraser** and right-button erasing work while
the simulation runs through the existing bounded Workbench disc queue and
authored-stamp recorder. A live stroke is not an atomic paused before/after
snapshot and does not create paused Undo/Redo authority. Line/rectangle/outline,
selection, Fill, copy/paste and their native history transactions still require
Pause. The controller retains the same pending-operation, recovery, source and
capacity fences for live brushes.
Fast press/motion/release sequences retain each admitted disc sample, including a
distinct release endpoint, through that existing bounded queue. The overlay does
not preview a paused interpolated stroke across unsampled live cells.

`set_workbench_control()` uses the existing `takeover()` path. It cancels pending
input/edges, tools, issued observations and command leases; advances control
generation; then establishes the new source. It preserves the live actor slot,
authored identity, run, RIDs, joint graph, pose, momentum and existing resource
and equipment state. Handoff does not reinstall terrain or reconstruct bodies.
Private controller state is allowed to reset on cancellation; it is not a saved
simulation checkpoint.
Hand-back retains the actor's current authored equipment selection even when it
uses model defaults because no prior source was remembered. Remembered prior
sources belong to the current authored world: a new authored installation clears
them, and retained actor edits retire entries for deleted/replaced instances.

Disabling decisions applies the same cancellation semantics while leaving the
body physically present. Passive control leaves physical forces and contacts
active without autonomous drive. Lease expiry cancels held actions rather than
inventing a release edge for charged equipment. Per-actor fault and command
diagnostics remain separate. Missing external output simply expires that actor's
authority; the cellular owner never waits for inference.

Pause freezes gameplay progression and retires current input. Step uses the
ordinary acknowledged Workbench step. Both pause edges revoke session authority
synchronously with worker cancellation, including Pause followed by Play within
one process frame. Resume publishes a fresh neutral body/equipment frame before
further physical progression. A refused body frame stops both owners with an
explicit error; Play and Step remain unavailable until Reset, Restore or a
successful authored preparation installs a valid owner. Focus loss or entry into a control panel
cancels affected human input and requires controls to be released before they
rearm; it does not retire unrelated NPCs. Restore, world replacement, deletion,
replacement and application close retire the affected sessions and observations.
Reset/replacement/equipment Apply use explicit authored preparation and may
restart controller and resource state; they are distinct from live handoff.


### Retired native response and fresh physical observation

An interstitial coupling response belongs to its physical session, epoch, body
sample, native World generation and exact material revision. A later authoring
publication can invalidate that response while the offered body sample remains
unchanged. The worker retires the obsolete result and completion while retaining
the identity of the sample already prepared by native code. The native serial
freshness rule continues to reject a second preparation of that same observation.

The copied physics mailbox carries a bounded retirement receipt containing the
owner, sample and prepared/retired revisions. Main checks the current physical
owner, current mailbox, outstanding wait and lifecycle fences before asking its
existing physical session to pack a fresh observation of the actual RIDs.
This operation advances the observation serial without advancing Rapier or
applying an obsolete force packet. Existing equipment/effect queues and emitter
cadence retain their normal admission and consumption rules.

Pause, cancellation, stopped workers, persistent capture, prepared replacement
and pending reset continue to block this refresh. An explicit Resume follows the
existing fresh neutral publication path. Step retains its existing one-request
mechanical/native command boundary. Old receipts cannot republish after a newer
sample, a completed owner replacement or a retired session.

The implementation is in Main's `_refresh_retired_workbench_sample()` and the
worker's copied `workbench_retired_sample_current()` gate. The worker never reads
a main-thread RID, and this repair adds no native build input or runtime change.

## Paused placement and live physical grabbing

The existing toolbar tool selector has **Live grab** and **Place / rotate**
choices. The one Configuration window contains Actors, Controllers, Equipment,
Physics, Capacity and Diagnostics. Opening it revokes active pointer/human
commands without pausing independently scheduled actors. Inspection is distinct
from explicit piloting, and selecting either manipulation mode blocks human
drive/equipment input while leaving NPC authority local to each actor.

Paused placement captures copied current part transforms, model/instance/run
identity, assembly origin and geometry. The preview transforms every current
part around the same origin; it does not prepare native owners on mouse motion.
Q/E rotate, Shift Q/E use one degree, arrows nudge and Shift arrows use the
configured fine move distance. Optional grid snapping applies to the assembly
origin; Shift drag bypasses it. Release or Enter submits one prepared owner.
Escape, right-click, focus loss, opening Configuration or release outside the
canvas cancels the preview. All physical corners and conservative native masks
must remain in bounds. Existing developer hard-terrain overlap semantics remain
available; overlaps do not gain privileged collision or material deletion.

Commit retains the current articulation of a supported assembly, rotates real
colliders/joint frames, clears the moved actor's momentum, and updates its
authored spawn and orientation. Other supported poses and native cells transfer
through the existing prepared transaction. Controllers/resources may restart.
The old owner and authored document survive failed preparation. Retained
transactions explicitly refuse an actor whose equipment has been released,
fixed or reattached with changed anchors: reconstructing the authored topology
would change its live joint graph. Explicit Reset/Replace of that actor restores
the authored graph; removing it also removes the retention requirement. This is
not a general simulation checkpoint mechanism.

Live grab picks a real part collider and a local point on that body. The session
applies an implicit damped spring through bounded point forces, accounting for
translational and rotational response. It never teleports a running body,
disables collision, changes its producer or replaces the joint graph. Default
stiffness/damping/maximum force are 160/24/24000; configurable finite ranges are
5–2400, 0–160 and 10–1000000, with additional bounded acceleration/torque safety.
Only the grabbed actor's drive decisions/actuators are suppressed. Grab/release
revoke its old command leases and observations; release resumes its compatible
source. Other independently scheduled NPC/policy actors keep their own
generations and schedules. The exclusive Grab/Place input mode neutralizes the
human pilot's keyboard/equipment input even when another actor is selected;
returning to Paint/ordinary interaction requires released controls before rearm.

Temporary ownership stores a weak session reference, run/epoch/instance/part
identity and a local anchor. Each force application resolves and checks the
current real body. Release outside the canvas, Escape, focus loss, Pause,
configuration entry, Save/Flatten, actor/world replacement, worker failure and
session teardown end the force. Fixed/frozen equipment cannot be grabbed. No
temporary grab state enters the authored document. The preview and spring line
are presentation only and own no simulation body or native cells.

## Producer and policy interface

Authored sources are `human`, `scripted`, `policy` and `passive`. `scripted` maps
to the existing session's `demo` producer. The UI calls it **Scripted NPC**, not
AI. A policy source additionally chooses `fixture`, `external`, or the opt-in
AMBIENT-001 `ambient` adapter. The latter appears as **Procedural NPC / Ambient**
and composes validated modules over copied observations; see the
[ambient contract](ambient-actors.md) and [owner guide](../operations/ambient-workbench.md).
It uses the existing issued-observation and leased-command path. The fixture is
a deterministic local test producer that obtains actual issued observations and
submits the same leased command envelope as an external caller. Selecting
External Policy does not start an HTTP service, neural model, SLM or LLM.

| Workbench API | Meaning |
|---|---|
| `select_instance(instance_id)` | Inspect without changing producer |
| `pilot_id()` / `pilot_instance(instance_id)` | Inspect or explicitly change the human pilot; takeover is live |
| `hand_back_pilot()` | Restore the previous compatible source, or the model's scripted default |
| `set_actor_control(instance_id, control)` | Validate and switch source/enabled state/cadence/policy adapter; rejects starting-equipment changes |
| `actor_observation(instance_id, false)` | Copy current diagnostic observation; does not issue new command authority |
| `actor_observation(instance_id, true)` | Issue a fresh physical policy observation for an enabled, running policy actor |
| `submit_actor_policy(instance_id, command)` | Resolve stable authored identity to its current slot, then submit through session producer/freshness checks |
| `physical_actor_session.workbench_control(instance_id)` | Copy source, run/epoch/slot/generation/tick, lease, sequence, per-actor accepted/refused counts, decision costs and diagnostics |

An in-process integration uses the same adapter available in the panel:

```gdscript
var view := workbench.actor_observation(instance_id, true)
if not view.is_empty():
    var action := {"move": Vector2(0.5, 0.0)}
    var command := CyberPhysicalActorSession.make_command(
        view, int(view.last_sequence) + 1, action, 12)
    workbench.submit_actor_policy(instance_id, command)
```

`make_command()` copies the run, epoch, physical actor slot, issued observation
identity/tick and applicable equipment identity. The caller maintains monotonic
sequences and must use a fresh observation after cancellation, takeover, expiry
or replacement. A policy command uses version 2 and
`kind: physical_wire_action`; its bounded lease is 1–18 physical ticks. Local
decision intervals are 1–12 ticks. The script scheduler collects copied views
before submitting the independent decisions, at the existing physical tick
boundary. Decision time is recorded separately from native and Rapier progress.

Wrong actor, producer, run, epoch, generation-bound observation, repeated
sequence, expired lease, unissued observation and sampled command kinds refuse.
Knowing a reused physical slot is insufficient: a replaced actor has a new
authored identity and retired run/observation authority. No diagnostic view
exposes mutable native cell storage or PhysicsServer objects.

The panel's **Issue observation** prepares an editable JSON envelope. **Submit
command** keeps that envelope's original identity and therefore demonstrates
stale-output refusal when editing takes too long. **Send fresh test action** is
explicitly a local test producer: it issues a new observation and binds the edited
action values immediately. It does not relabel a delayed external reply as fresh.

## Reuse and research boundaries

Ordinary physical scripts reuse `physical_actor_script.gd`, including its local
contact/support, direction changes, stall recovery, resource, grip, rope and
player feedback. That script uses `physical_usable_script.gd` for suitable
equipment. The small Workbench adapter supplies copied observations and actions;
the existing rig/controller still applies every motor force.

4LY reuses `physical_flight_teacher.gd` for a goal-relative patrol between bounded
authored endpoints and `physical_flight_controller.gd` for the existing plant.
It reports local obstacle sensing as unavailable rather than importing Flight
Lab's evaluator or privileged arena queries. Existing Workbench flyers use a
small local pose/velocity feedback adapter that submits existing fleet action
values; their established fleet controller continues to own actuation.

ACT-001/002 sampled actors remain owned by `actor_prototype_session.gd` in the
native-worker scheduling lane. They are **not an alternative representation
inside this composition release**. A physical observation is never presented
as a sampled v1/v2 array. A caller wanting a learned policy should consume the
physical observation contract and return its supported bounded action values.

Thunderbowl's full controller contracts include sampled self-state layouts,
team/neighbor visibility, virtual tag readiness, messages and arena lifetime.
Physical Workbench has no implicit authority for those fields.
`workbench_reactive_policy.gd` reuses the actual
`examples/thunderbowl/controller_base.gd::_wire_toward` helper for policy-fixture
actors whose physical profile has ground/walk movement and an ordinary primary
jump. It excludes player-controller rigs, charged jumps and flight. The current
compatible models are Runner, Crawler, Scout and Rocker, selected by capabilities
rather than a model-name dispatch table. The adapter projects only copied self
motion/support and a bounded patrol goal into the pure
helper, uses local wall/stall feedback to change direction, then returns physical
move/aim/effort/jump values. Its diagnostics identify
`thunderbowl-wire-to-physical/v1`; it does not claim to run a sampled actor. The
Mixed Workshop's player Buggy continues to use its existing physical player
feedback through the same policy envelope.

Direct sampled metal actuation, oracle targets, virtual tag combat, NCA weights
and smart-link requests are not Workbench motor commands. The steering reuse
imports no arena, combat or messaging owner. Coordination and a slow
model-intention adapter require explicit future schemas and budgets. An untrained
NCA is not a trained NPC, and the smart-link contract is not an operational
model service.

## Physical equipment and material authority

Compatible physical rigs retain the existing ACT-005 32-item catalogue, mount,
hit/mask validation, cooldown, charge, release/attach and native material
accounting. The Workbench bridge maps each equipment part to its actual native
proxy ID, including offsets after a compound flyer. Main publishes the copied
body sample and equipment frame together through the existing worker boundary;
native receipts return to the matching session.

Physical ACT-004 effects and the ACT-005 engine receive the committed Workbench
canvas extent, so valid tools on a 2048 × 1024 landscape are not clipped to a
historical 1024-cell laboratory width. Coordinates outside the committed extent
still refuse. Sampled actor/usable contracts keep their own bounds. The worker
uses the existing cancellation mutex across the bounded physical effect apply,
so cancellation cannot overtake validation and leave a late material write.

The example gives Runner a Brick Stamper, Crawler a Powder Vacuum and Skimmer a
Water Lance. These demonstrate deposition, excavation and liquid emission with
native `physical_usables` receipts and `changed_cells`; they do not acquire human
paint permissions. Model/tool behavior remains local and resource-bounded.
Crawler starts at `(300, 350)` on the solid approach to the granular patch.
These ground mechanisms obtain traction from real Rapier hard-terrain or body
support. Native granular support alone does not become a grounded contact:
placing a rig on a thick loose-powder bed can strand it until legitimate
equipment clears enough material. The example preserves that boundary instead
of granting a controller artificial traction or material-edit privileges.
Autonomous tools never use or capture the human PAINT pointer. Human tools use
explicit tool keys/gamepad controls and the observed equipment identity.
Workbench also disables the legacy slot-zero mouse equipment adapter: an
equipped scripted actor in the first physical slot cannot consume pointer input
or have its generation cancelled by the old single-player path.

Live source switching preserves the current item. **Apply equipment / restart**
is a separate authored prepare operation that changes the starting loadout,
retains live material cells/body poses where supported, and explicitly restarts
controller/resource state. No item is silently attached to a model without a
mount. Native refusal retains the old applied arrangement.

## Authored data, options and compatibility

The root remains **Setup-v2**. An actor retains `id`, `model`, `hash`,
`spawn` and `options`, and may add this strictly validated extension:

The optional actor field `spawn_rotation_degrees` is a finite value in
`[-180, 180]`, defaulting to zero when absent. It rotates the starting physical
assembly, not merely its artwork. The optional root `sandbox_capacity` has
exactly `version: 1`, `logical_limit`, `body_limit` and `proxy_limit`; all limits
are finite integers in their supported ranges. Missing metadata preserves the
accepted 8/64/64 admission. Saved larger compositions retain their budget and
reopen without truncation. JSON numeric text round trips retain authored angle
precision; private leases, live articulation and momentum remain unsaved.

The existing optional controller object is:

```json
"control": {
  "version": 1,
  "source": "scripted",
  "enabled": true,
  "decision_ticks": 6,
  "policy": "fixture",
  "usable_index": 3
}
```

All six keys are required when the optional block is present. The ambient
candidate additionally permits `ambient`, an authored version-1 profile; the
`ambient` policy adapter requires it. A retained valid profile may remain attached
during human handoff. No ephemeral timers, RNG state or command authority enter
the saved profile. Other unknown keys,
versions, sources, adapters, nonintegral numeric fields, incompatible items and
out-of-range cadence refuse. `usable_index: -1` means no starting usable.
Absent control on valid legacy flyers/barrel uses the established human/passive
defaults, without adding fields during read. Existing fleet and barrel definition
hashes are retained. Added physical hashes are versioned hashes of the full
prepared catalogue definition, including the equipment topology.

Existing per-instance options retain their original numeric bounds: response
budget 5–80; mass/inertia multipliers 0.01–64; flyer thrust/torque 0–64; flyer
boost 1–8. RFT requires budget 20. Non-flyer models reject the flyer-only
thrust/torque/boost knobs unless they retain neutral values 1/1/2. 4LY's frozen
plant also requires mass/inertia 1/1. The UI disables irrelevant controls. Device
and key preferences are not part of the actor's authored control block.

Reusable model defaults are the existing catalogue/profile definitions and the
registry's copied `default_control(model)` values; independent placement starts
from those values, and **Defaults** restores the established neutral option
multipliers. Per-instance edits are saved with that actor. This release does not
add a separate owner-authored reusable preset library.

Setup, generated-start and material-baseline readers all canonicalize validated
actor/control integer fields after JSON decoding. The extension does not change
generated terrain fingerprints, material payloads, ordered PAINT history or
Flatten's material-only semantics. Older binaries can refuse a new extension;
they must not silently drop it. Invalid data never causes a partial save rewrite.

Save stores the authored composition and accepted environment edits. Load/Restore
reconstructs actors at authored spawns with their configured producers/equipment.
It does not restore momentum, joint state, evolved cells, controller memory,
outstanding leases or policy observations. Flatten remains the explicit material
baseline operation; it does not turn the save into a live-physics checkpoint.

## Qualification boundaries

The ordinary scene test
[`test_workbench_actor_composition.gd`](../../godot/tests/test_workbench_actor_composition.gd)
uses real Workbench preparation, native cells, Rapier actors, UI APIs, equipment
receipts and authoring history. It checks concurrent motion/contact, live handoff,
policy freshness and expiry, pause/focus, editor transactions, failed preparation,
slot reuse and fresh-process save/reopen. The running paint case sends actual
viewport mouse events through canvas `gui_input` and the PAINT controller,
checks material publication and continuing NPC actions, exercises live Eraser,
checks a complete same-frame press/motion/release gesture, and refuses a running
precise shape. Custom-item fallback hand-back and a new authored installation
exercise the lifetime of remembered prior sources. An equipped first-slot NPC
protects the pointer/legacy-input boundary. A same-frame pause/resume adversary
checks synchronous producer revocation and continued native/Rapier progression;
each gameplay phase requires the native owner to advance its requested interval,
allowing one completion still awaiting render publication. The human ground
pilot case checks an admitted and applied movement command. Its headless input
substitution is the unavailable OS focus predicate. Three explicit failure
phases send a negative readiness response through the real prepared-owner
protocol after native preparation exists. They check pending pilot/workshop
intent cleanup and a running cast's exact pose, momentum, resources and authority
at the rollback boundary. They do not substitute cells or physics. Optional PNG
capture refuses a headless display. A separate cancellation adversary retires a
real worker equipment generation, checks that its refused replacement frame
cannot permit further Rapier steps, and requires explicit Reset to recover.

The catalogue test covers old/new codecs and malformed data. Session and native
coupling tests cover more models/capacity/adversaries than the saved example.
Their source-backed procedures and exact commands are in the owner guide; dated
qualification evidence must identify the tested source and matching runtime.
The native response-owner capacity change requires rebuilt Windows and Linux
runtime candidates. A schema or headless pass does not constitute graphical
playfeel acceptance, a Windows execution, or a broad performance result.


The additive
[test_workbench_response_retirement.gd](../../godot/tests/test_workbench_response_retirement.gd)
constructs an exact retirement ordering using a real native World and physical
RIDs with an unstarted worker thread. Its negative control retains the native
duplicate-refusal rule; the repaired path checks fresh pose publication, queued
action consumption, pause/resume, single-step and natural cleanup.
The ordinary threaded
[test_workbench_actor_interaction.gd](../../godot/tests/test_workbench_actor_interaction.gd)
remains a separate requirement. A constructed ordering does not identify the
exact cause of an earlier hosted failure whose refused packet was not retained.
[Response-retirement qualification](../audits/workbench-production-completion-002/response-retirement-qualification.md)
keeps those scopes and their actual executed results distinct.
