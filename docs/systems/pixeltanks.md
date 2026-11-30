---
title: PixelTanks mechanical workshop
status: Approved design
document-kind: contract
scope: Tracked vehicle composition, native terrain authority and experimental machinery
canonical-for: [pixeltanks-mechanical-workshop]
last-reviewed: 2026-11-30
related-documents: [../operations/pixeltanks-programme.md]
---

# PixelTanks mechanical workshop

**Implementation in progress / Draft-HOLD.** No runtime or owner acceptance is asserted by this initial registration.

The accepted source is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The mission adds an independently executable native workshop reached from Shared Workbench and the feature launcher. It retains the selected Rapier runtime and native cellular engine.

## Ownership and composition

An exclusive native World owns all cellular state. A dedicated main-thread workshop owns that adapter and changes it only between semantic ticks. A private Rapier space owns every mechanical body and joint. Vehicle and equipment definitions are separate from input, observations, native cargo and live RIDs. Material snapshots contain copied values. No native worker accesses Godot APIs.

The existing Workbench bridge samples actual body properties, applies native cellular responses, and manually steps Rapier. The initial workshop follows the already established synchronous physical-arena schedule. This explicit experimental host avoids concurrent mutation of ordinary Workbench's worker. Further asynchronous convergence is a measured follow-up, not silently implied.

## Mechanical alternatives

The first candidates are sampled spring-damper suspension with distributed traction, and physical suspended wheels with a visual track. A virtual belt is explicitly an approximation. Fully articulated link tracks remain a separate bounded laboratory target. Gravity loading controls act on the assembly without changing inertial mass; ballast changes actual mass and inertia. In two dimensions there is no conventional yaw/differential steering claim.

## Terrain and equipment

Reuse conservative native cell relocation and local hard-surface invalidation. Bounded native cargo owns collected material; GDScript keeps receipts and added mass only. Tool output must be blocked rather than deleting retained cargo. Granular support/traction parameters are simulation approximations unless backed by an actual unit calibration.

## World and lifecycle

All canvas labels are height × width; engine vectors remain width,height. Target horizontal 1024×8192 and vertical 2048×4096, with compact laboratories. Runtime material work is bounded spatially. Camera visibility never decides whether a physical region is simulated. Collider rectangles retain the 32,768 cap.

Held inputs are cleared on pause, focus loss, reset, selection, load and destruction. Persistence must bind native physical state, cargo and mechanical configuration at one paused boundary; live solver caches are reconstructed and are not exact Rapier replay.

## Qualification

Source presence, automated native/Godot checks, hosted graphical execution, extracted Windows package and owner physical evaluation are separate evidence classes. Semantic throughput is completed native/physics transactions per wall time, reported separately from rendered frames. Unavailable measurements remain unavailable.
