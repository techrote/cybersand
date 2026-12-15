---
title: PixelFlyers immediate mass-property synchronization
status: Current
document-kind: contract
scope: Pinned Rapier synchronization and strict immediate impulse qualification
canonical-for: [pixelflyers-mass-properties]
last-reviewed: 2026-12-13
related-documents: [../research/pixelflyers/post976-aircraft-recovery.md, ../operations/pixelflyers-post976-owner-guide.md]
---

# PixelFlyers immediate mass-property synchronization

## Post-976 recovery disposition

Experimental / Draft / HOLD. Recovered from donor commit
`9d65055d4f515b40e05c8f0c385404a5360da72d` with its original adverse results
and narrow backend contract retained below. Historical checkpoint observations
are not new post-976 executions. The implementation and strict physical fixtures
are recovered onto admitted main; the current candidate must report its own
runtime identities and actual first-impulse results before qualification.


Status: implementation candidate requiring the strict Linux and extracted Windows gates. This record does not turn the previously passing hydro workload into proof of correct first-impulse dynamics.

## Observed defect and qualification scope

The local actual-Water witness was strengthened after checkpoint `a8f989222c7a3e4cb3623d4a2a9470ee27eaa458` to compare the immediate physical velocity change with the native impulse divided by current aircraft mass, and the angular velocity change with native torque impulse divided by current inertia. At correction-free sampled receipts the absolute tolerance remained `0.0001`. That run reported 31,607 checks and four failures: two linear and two angular. Its temporary diagnostic report was not committed before the executor became unavailable; the count is a session observation, not a recoverable evidence artifact.

The strongest source-backed explanation is delayed solver mass-property recomputation for explicitly authored mass, centre of mass and inertia. The two fully immersed first-step cases are the leading hypothesis for the four failures; the previous run lacked case/tick labels. The new witness records those labels and before/after state instead of assuming that hypothesis is proved.

The checkpoint's existing 31,553-check CI hydro suite passed before this independent impulse oracle was included. It establishes its original assertions only. No threshold is relaxed to accommodate the new failures.

## Exact runtime provenance

The checkpoint's [Linux runtime provenance](../../godot/addons/godot-rapier2d/runtime-provenance.linux.json) and [Windows runtime provenance](../../godot/addons/godot-rapier2d/runtime-provenance.windows.json) pin Godot Rapier addon tag `v0.35.2` to upstream commit `172c66f5a88bf1164c2b8cf2d775ed889edefd75`, with Rapier crate `0.35.1`. The upstream tag was independently resolved to that exact commit. The Linux binary SHA-256 is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`; the Windows binary SHA-256 is `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7`.

The repository's [cooperative BVH build lock](../../third_party/rapier-bvh-build.lock.json) and its pinned patch affect the deferred BVH receive in the physics pipeline. The reviewed patch does not change the body/mass paths below.

## Source chain

The reviewed primary source is the pinned upstream revision, not a moving branch.

- [rapier_body.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs): `mass_properties_changed` marks a pending update when automatic inertia or automatic centre of mass is active. When both are custom, it instead calls `apply_mass_properties(false)`. `force_mass_update` runs only when the pending flag is set. A zero inertia parameter enables automatic inertia and marks pending; restoring a positive custom inertia does not clear that pending flag. `update_mass_properties(true)` preserves restored custom values, updates the reported inverse inertia and requests an immediate solver recomputation.
- [rapier_wrapper/body.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/body.rs): `body_set_mass_properties` sets additional mass properties but calls `recompute_mass_properties_from_colliders` immediately only when `force_update` is true. Impulse methods apply directly to the live Rapier body.
- [rapier_physics_server_impl.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/servers/rapier_physics_server_impl.rs): the central and torque impulse entry points call `force_mass_update` before the physical impulse.
- [rapier_direct_body_state_impl.rs](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_direct_body_state_impl.rs): the inverse-mass and inverse-inertia getters expose addon cached values. Reading those getters is useful diagnostic evidence, but it cannot replace an independent physical impulse test.

## Narrow runtime contract

`res://scripts/pixelflyers/mass_properties_sync.gd` supplies:

```gdscript
static func synchronize(body: RigidBody2D) -> bool
```

The caller owns a live dynamic body and its attached shapes on the main thread. Authored mass and inertia must be finite and positive, and the centre of mass must be custom and finite. Call after body/shape attachment and after each accepted geometry, cargo or ballast update, before any nonzero impulse or receipt-dependent publication.

The helper performs three server calls: request automatic inertia with raw zero, immediately restore the exact authored inertia, then apply a zero central impulse. This marks the missing pending update and synchronously executes the existing addon recomputation using the restored authored values. It advances no timestep and writes no pose, linear velocity or angular velocity. The temporary automatic setting never reaches a simulation step. The original node's authored inertia property remains unchanged.

Afterward, the helper requires positive finite reported inverse values that match the current mass and inertia to relative tolerance `0.00001`. Failure must be propagated by the rig. This is specifically a dynamic-body contract; freezing, thawing and subsequent activation remain the caller's lifecycle responsibility. A zero impulse may wake the body, and no sleep-preservation guarantee is claimed.

The rig's established centre-of-mass velocity correction remains necessary when material distribution changes. Synchronizing the solver matrix does not replace that physical continuity policy.

## Independent regression witnesses

`test_aircraft_hydromechanics.gd` retains the original actual-Water cases and native material accounting. At ticks 0, 120 and 599 and at the first nonzero native impulse, it records reported inverse properties, the exact native row, bridge application details, immediate physical before/after state and the subsequent physical step. Correction-free receipts must satisfy both original physical impulse equations at absolute tolerance `0.0001`. Duplicate delivery must still leave physical state exactly unchanged. The fully immersed intact case also freezes and thaws its actual body, then invokes the production session's retained-motion adoption. That lifecycle must preserve authored mass/inertia and advance no simulation step before the same strict first native impulse oracle.

`test_flight_mass_transition.gd` checks initial aircraft and each actual accepted cellular payload mass transition. Before any timestep, a known central impulse and a torque impulse with a bounded expected angular change probe the current solver mass and inertia. Equal opposite physical impulses restore motion without assigning velocity. The test separately checks the addon's reported inverse fields, physical response, unchanged pose/material properties and existing rotating material-point velocity continuity.

Neither test calls the synchronization helper itself: the production rig must do so. Therefore a passing test exercises the actual runtime integration, rather than repairing the fixture behind its back.

Actual isolated Linux and extracted Windows results must be attached to the source commit that includes both the helper and its rig call sites. Until then this remains a source-backed candidate fix with strict diagnostic gates.
