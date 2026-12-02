---
title: PixelTanks mechanical workshop
status: Approved design
document-kind: contract
scope: Tracked vehicle composition, native terrain authority and experimental machinery
canonical-for: [pixeltanks-mechanical-workshop]
last-reviewed: 2026-12-02
related-documents: [../operations/pixeltanks-programme.md, pixeltanks-mobility.md, pixeltanks-terrain.md, pixeltanks-equipment.md, ../operations/pixeltanks-evaluation.md]
---

# PixelTanks mechanical workshop

**Draft/HOLD.** Implementation, automatic qualification and owner physical acceptance are separate. Source-built campaigns, original logs and the exact candidate manifest determine what has executed successfully. A parser run does not qualify the native runtime.

Accepted baseline: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Principal implementation: `godot/scripts/pixeltanks/`; native coupling: `godot/native_extension/pixeltanks_terrain_adapter.inc` and `workbench_granular_coupling.inc`.

## Ownership and execution

An exclusive native World owns all cellular material. The dedicated mechanical Workshop accesses that World on the main thread, between semantic ticks. A private Rapier space owns the physical assembly. It is manually stepped through the inherited Workbench bridge; the ordinary asynchronous Workbench worker does not simultaneously mutate this World.

The feature launcher and Shared Workbench expose the entry. The implementation reuses the existing engine, material catalogue, collider extractor, physical actor rig, physics backend and persistence adapter. Switching from ordinary Workbench does not migrate its currently open World. Shared asynchronous scheduling remains a future convergence task.

The transaction order is explicit:

1. Read transient controls and sample suspension/actuator states before applying bounded impulses.
2. Update assembly loading and mechanical topology.
3. Preview geometry to establish native occupancy without advancing sample history or displacing material.
4. Process bounded equipment and rut requests; apply native cargo receipts to actual bucket mass.
5. Publish the final body sample, including changed mass, inertia, centre of mass and friction.
6. Advance one native semantic tick and accept its matching body responses.
7. Apply amphibian thrust only against its current accepted native wet-occupancy receipt.
8. Reconcile changed hard-surface collider chunks.
9. Advance Rapier once, refresh observations and append bounded telemetry.

A native refusal, stale packet, non-finite pose or collider-capacity violation pauses the Workshop with an explicit reason. A partial transaction is not a successful semantic step. Physics objects and APIs remain main-thread owned. Native cellular work may use its inherited 1–8 worker budget inside the synchronous tick; one remains the default. The selected budget is persisted and a matched 1/4-worker witness compares actual physical state, mechanical pose and native/total timings.

## Configuration and composition

`pixeltanks_vehicle_definition.gd` creates fresh versioned dictionaries and validates authored envelopes. A definition contains chassis, mass, geometry, suspension, drivetrain, gravity and equipment properties. Portable JSON uses numeric arrays for vectors/colors. RIDs, constraints, held keys and telemetry do not belong to configuration.

`pixeltanks_vehicle.gd` owns the lead chassis, drive/suspension bodies and released ballast. `pixeltanks_articulated_vehicle.gd` composes two ordinary drive sections through an actual limited hinge. Ballast and trim belong to the lead section; drive and effective loading reach both. The host sees a flattened body/geometry list.

`pixeltanks_equipment.gd` owns machinery, powered joints, support legs and recovery constraints. External payloads enter assembly loading only while attached.

`pixeltanks_objects.gd` reuses `CyberPhysicalActorRig` for independent crates and girders. At most sixteen can be authored into empty, non-overlapping space. They are actual Rapier bodies and native moving boundaries. A girder is a loose liftable beam, not a completed bridge-layer vehicle.

Each physical part is registered through a small owner adapter, preserving the inherited per-owner part bound. There are no per-cell rigid bodies.

Up to four complete machines share the actual World and clock. Stable slots 1–4 own separate native cargo banks; an empty retired slot can be reused with a monotonically increasing generation. The selected machine receives transient input; other machines continue suspension, servo, contact and native coupling. Equipment requests are batched once and routed by bank and generation. Flattened body maps rebuild at explicit topology boundaries. Crane hooks target eligible loose objects and detached weights; another machine remains available to the recovery winch. Current hooks retain their own eligible target while competing hooks exclude it. Assembly collision exclusions are replaced before and after equipment advancement and after topology changes. Released payloads regain physical contacts and remain eligible for reacquisition; historical body ownership is not current attachment.

## Mobility fidelity

| Tier | Actual representation | Qualification meaning |
|---|---|---|
| Production | One chassis, sampled spring-damper suspension and contact-limited distributed traction | Selected from successful forward/reverse/braking and obstacle witnesses |
| Advanced | Physical wheels, constrained suspension, torque-limited wheel drive and visual belt | Rolling-contact comparison; unfinished obstacle passages remain recorded |
| Laboratory | Physical wheels plus twenty-four physical belt links and bounded joints | Contact/solver stress; friction-driven belt is not a toothed sprocket model |

All tiers share drive, reverse, brake, loading and telemetry concepts. There is no two-dimensional yaw or left/right steering claim. Topology is chosen at construction, not switched under load.

The force budget is distributed across contact demand. Suspension forces are sampled before any are applied, avoiding wheel-order damping feedback. Sampled suspension has mechanically active compression, rebound and travel limits; it is not arbitrary chassis translation.

Pump and Unweight change assembly gravitational loading, never global gravity or inertial mass. Simultaneous held inputs cancel to neutral effective loading. The neutral Godot gravity scale is authored acceleration divided by project gravity, not necessarily one. Ballast changes actual mass and inertia; trim updates mass distribution. Brace changes damping, Kick is a bounded drive burst, and ride-height controls change suspension targets. Dropped ballast becomes an independent body with explicit momentum semantics.

The local bridge samples geometry relative to actual centre of mass. Mechanical Worlds alone permit bounded changing mass, inertia, common centre shift and friction. The ordinary frozen Workbench property contract is retained.

## Cellular terramechanics and custody

Native MechanicalTerrainAccess is the sole authority for push, collect and release. It validates bounded regions and request identities, moves real cell tuples, activates affected regions and preserves material/state/temperature. Hard obstacles and unsupported classes are refused rather than erased.

Collected grains live in bounded native cargo banks. GDScript owns receipt bookkeeping and the corresponding density-model mass only. Receipt correlation retains the equipment-local identity and assembly generation while the facade allocates global native request IDs. Replayed local requests and requests from retired generations are rejected before native mutation. Reusing an empty slot starts a fresh local sequence under the next generation; it does not reset the global native sequence. An obstructed release retains its cargo.

Rut work uses actual sampled contacts and loading, with bounded cadence and per-tick budgets. Displacement changes support and leaves persistent native cells. There is no density compaction state and no downward chassis teleport. Pressure, friction, support and slip are model quantities; no SI pressure or calibrated soil constitutive law is claimed.

The implementation uses existing materials: ReinforcedConcrete ID 58, Wall 1, Sand 2, Water 3, Ice 9 and RawClay 103. RawClay is not a deformable mud model. Snow, cohesive compaction and detailed wet sediment remain future work.

Hard-surface revisions trigger the inherited chunk extractor and bridge reconciliation. Unchanged collider chunks survive. Small granular transfers do not trigger full-world hard-collider reconstruction. The 32,768 rectangle cap is checked before stepping.

## Equipment and recovery

The blade, boom, stick, bucket and crane links are physical bodies with actual constraints. Powered joints apply bounded equal/opposite impulses. Gravity feedforward accounts for downstream links, native cargo and attached payloads; damping samples precede impulses. Reported actuator torque is applied effort, not an unavailable solver reaction measurement.

The bulldozer pushes eligible native grains into available destinations. The excavator collects them into native custody, carries their mass and releases into empty space. Conservation counts both World and cargo. Partial unloading is reported as partial; completing an input schedule does not prove an empty bucket.

The anchor/winch is a bounded slack spring-damper tether, not a frozen chassis. It targets valid terrain or an independent body. Moving targets use local attachment geometry and equal/opposite forces. Support is rechecked geometrically, so harmless collider replacement does not detach a cable but removed support does. Sustained overload breaks the tether. Powered outriggers redistribute support through physical feet; loaded-machine stability is separately qualified. The Workshop distinguishes wheel contacts from touching feet. Paused restored foot extension is measured from current physical poses rather than a cached actuator step.

## Bounded amphibious convergence

Mechanical-only hydro admission adds native Water occupancy sampling for opted-in hulls. The retained stateless accumulator supplies buoyancy, drag and torque around the actual centre of mass. Fluid gravity stays fixed under Pump/Unweight while assembly loading changes. The legacy Water pressure response is replaced for opted-in hulls to avoid double application.

Water propulsion requires the exact current accepted wet receipt, with sample and session identity. Dry receipts, duplicates and stale topology sessions do not authorize thrust. Water inventory remains native-authoritative. No continuous fluid momentum field or reciprocal fluid-velocity feedback is claimed; the FreeMass flow proxy is zero. The native course exercises dry contact, partial immersion, floating support and shore exit.

## Worlds, authoring and navigation

Canvas labels are height × width; engine vectors remain width,height. Eight selections range from 512×512 to 2048×8192. Principal targets are 1024×8192 and 2048×4096, each containing 8,388,608 cellular positions. Native admission uses an explicit mechanical-world flag, leaving ordinary limits unchanged.

The Traverse has twelve named regions; The Ascent has an ascending terraced landscape. Six compact laboratories exercise suspension, traction, granular material, recovery, excavation and articulation. The Excavation Laboratory has a Sand gate in a reservoir wall: collection opens an actual Water path. These are initial authored layouts, not a claim of complete route traversal or sophisticated biomes.

Rendering reads only the current native crop, capped at 1024×768. The camera supports follow, look-ahead, damping, zoom, free pan and landmark navigation. Camera visibility does not control physical activation.

Painting edits the native World. Versioned vehicle JSON exposes supported definitions; common parameters are also available as rebuild controls. Validation precedes replacement. Object placement checks native cells and Rapier overlap. A component graph editor and ordinary-Workbench actor migration are not implemented.

## Physics Lab and observations

The experiment catalogue builds a fresh prescribed environment and vehicle, retains the supported selected fidelity and schedules actual runtime controls for a declared semantic duration. Workloads include drops, stairs, slopes, granular passes, loading, recovery, ballast, payloads, excavation, bulldozing, physical links and compound excitation. Completion is not automatic physical acceptance.

Measured body pose/velocity, mass/inertia, counts, actuator state, cargo, receipts and subsystem durations are distinct from model estimates. Semantic steps per second count completed native/Rapier transactions; rendered FPS is independent. Godot allocation monitoring is not total process/native memory.

Mechanical history is capped at 600 observations and terrain receipts at 240. Session JSON includes the candidate source, definition, state and bounded histories. No unbounded storage or exact deterministic replay is claimed.

## Continuation and lifecycle

A paused continuation binds canvas, native physical bytes, native cargo, vehicle definition, poses/velocities, ballast/trim, detached weights, articulated targets, support deployment and independent objects. The envelope has a length bound and SHA-256 integrity check; object deserialization is disabled.

The additive `fleet_identity` record preserves active slots, their generations,
and all four generation counters, including retired slots. Active slots may have
gaps or arbitrary array order, and the primary saved machine need not own slot
one. Older schema-one saves without this record derive their original generation
one identities. Counter exhaustion at 2,147,483,647 refuses reuse rather than
wrapping. Soil contact submissions and equipment receipts carry the same current
assembly generation.

Restore prevalidates typed envelope fields, constructs a fresh candidate, admits native extent/tick identity, validates every assembly and reconciles every native/equipment cargo bank before adoption. Refusal retains the running World. The admitted viewport stays in its original subtree because reparenting invokes body exit callbacks.

Live recovery tethers and hooks are intentionally released on reopen. Articulated constraints are reconstructed; Rapier warm-start caches are not serialized. Held controls clear on pause, focus loss, reset, load and destruction. Restoration preserves the complete serialized CYPS bytes and native cargo. Transient occupancy and native granular observer history are reconstructed. Full live physical hashes are compared only at matching coupling phases.

Teardown retires bridge handles, equipment constraints, vehicles, passive rigs, colliders, textures and the private viewport. Lifecycle tests exercise topology changes and loaded continuation, not merely fresh startup.

Individual retirement retains at least one machine. Admission checks the actual
native cargo bank and parcels, copied equipment custody, pending material work,
outgoing hooks/tethers and incoming attachments from peers before retiring any
body or constraint. Every native grain must be deposited and every attachment
explicitly released. A carrier that still owns a dropped ballast body is retained
until World replacement; individual retirement cannot erase that independent
mass. Empty retirement preserves the current World, native clock, other machines
and selected identity. The actual Linux
[fleet lifecycle witness](../research/pixeltanks-mechanogenesis-001/gamma-fleet-qualification.json)
records stable-slot reconstruction, cargo reuse, physical towing and refusals.

## Evidence and release boundaries

Development CI checks scripts and bare Rapier mechanics with retained parse dependencies. The full campaign builds exact Linux and Windows native binaries, runs focused native/Godot tests plus existing Workbench regressions, and seals an evaluator only from passing Windows evidence. A second Windows job extracts and launches it as an owner would.

Evidence retains source, engine/backend identity, original logs and scope. Hosted execution does not substitute for the owner's Windows 11 / Ryzen 5600X / TITAN RTX assessment. The PR remains Draft/HOLD and cannot merge automatically.
