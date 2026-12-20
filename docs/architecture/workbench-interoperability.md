---
title: Workbench interoperability for vehicles and destruction
status: Approved design
document-kind: contract
scope: Permanent requirements, current integration boundaries and staged acceptance of mixed Workbench sessions
canonical-for: [workbench-feature-interoperability]
last-reviewed: 2026-12-20
related-documents: [shared-workbench-authoring-data.md, cumulative-workbench-mechanics.md, rapier-owned-physics-sessions.md, ../decisions/ADR-007-rigid-body-cellular-coupling.md, ../decisions/ADR-008-bounded-approximate-fidelity.md, ../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# Workbench interoperability for vehicles and destruction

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

**Planned.** Preserve the Workbench prepared transaction for placement. Bound
the number of bodies, parts, projections and edits before replacing a session.
An accepted retained edit may deliberately rebuild actor membership while
keeping cells. Normal pilot handoff, camera, tools and HUD must leave the active
World and physical session intact. Release input at handoff. Keep one advancing
owner, one presentation clock and the existing pause, failure and teardown fences.

For Structures start with a passive actor and a coherent body. The native
`godot/native_extension/mechanical_native_interval.inc` segment commit accepts
coherent poses and a Workbench sample. `object_shard_owned_session.gd` currently
sends an empty sample and reconciles material members. Extend registration and
observation together. Prove disjoint IDs, contact, force response, material
custody, pause and teardown before replacing the exclusive lease. Resolve the
M5 and Structures gravity assumptions explicitly. Never delete a refusal to
make a fixture appear to load.

## 4. Reusable actor capabilities

**Planned.** Extend the existing catalogue and physical session. Keep model IDs,
authored instance IDs, ephemeral slots and physics identities distinct. Start
tracked integration with a single sampled chassis on painted solid ground using
a namespaced model ID. The saved ID `scout` already names a different rig.
Reuse the vehicle definitions and drive code. Add deformable contacts, load and
equipment only with worker-owned sampling, custody and accepted mass updates.
Avoid an extra terrain solver or private tick inside the rig.

## 5. Workbench authoring

**Planned across all categories.** Place, inspect, tune, duplicate, remove,
possess, release, edit terrain, save and reopen through ordinary controls.
Keep the existing [authored start semantics](shared-workbench-authoring-data.md).
Preserve actor options, spawn, edits and supported environmental configuration.
Validate IDs, schema and budgets before publishing. An unsupported reconstruction
must explain the conflict and preserve the prior document. A full live snapshot
requires a distinct contract.

## 6. Physical interactions

**Planned regression ladder.** Start with piloting two registered actors and
editing native Water terrain. Next verify actual aircraft contact on a moving
deck, a tracked machine boarding and displacing the hull, and a fracture opening
a flood path. Add chemical attack and cargo handling. Record accepted poses,
contact partners, impulses and material accounting. Coexistence, wake flags,
rewound moves and graphical overlap alone cannot qualify these cases.

## 7. Authorable gameplay

**Planned.** Build scenarios from ordinary documents plus optional objectives,
trigger conditions and bounded actions. Evaluate progress against acknowledged
state. Submit effects through existing actor or World commands, handle refusals
and define reset behaviour. The player can switch back to editing the same
canvas. Keep isolated workshops as specialist diagnostics during migration.

## 8. Continuous qualification

**Required for each affected combination.** Exercise ordinary placement,
pilot transfer, a real interaction, editable materials, save/reopen, cancellation
and capacity refusal. Test stock and opt-in controls on matched starts. Record
platform, source, runtime, native and physics steps, render performance and
step costs at a 60 Hz target on normal and busy scenes. Test restored starts
in a fresh process before claiming durable portability. Preserve negative
evidence and distinguish desktop from Web. Add repeatable mixed checks to the
applicable regression suite as each path becomes available.

## 9. Comprehensive Workbench UI and UX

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
