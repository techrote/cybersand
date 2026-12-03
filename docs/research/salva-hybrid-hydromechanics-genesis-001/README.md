# Salva hybrid hydromechanics Genesis — initial experimental source

**Draft/HOLD. No runtime, physical or owner qualification is implied by this source.**

Foundation: #863, commit `44a31859e10d270505d17a78d099d6088328581c`.
Consumer programme #886 is not modified. ADR-009 remains binding: native cellular liquids are authoritative, and the native save schema and default launcher are unchanged.

## Run

From an already materialized CyberSand checkout with the selected Godot 4.7 editor and matching native/Rapier libraries:

```
godot --path godot --editor --headless --import
godot --path godot res://experimental/salva_flow/workshop.tscn
godot --headless --path godot res://experimental/salva_flow/workshop.tscn -- --salva-probe=64
```

The laboratory intentionally occupies a new private World2D. The single owner deactivates automatic advancement, calls the same public static step/flush methods used by CyberRapierPhysicsBridge, and advances precisely one 1/60 s interval per requested step. This is not the #886 segmented production owner and no native World is bound. Particle lifetime and debug processing are off. The scene uses a process-local radius setting before constructing the private space and restores it on exit. It does not change project settings on disk.

Initial editable scenes: sandbox, released dam, floating bodies, pinned rotor, viscosity bench. Click actions, pause, step, reset, bounded external faucet and removal are implemented at source level. The mesh uses one MultiMesh with one packed transform upload per observation; it is independent of ordinary native rendering. Water-like/density/effect presets are research names, not native material laws. Wheel angular velocity is an observation, not evidence of torque, work or conversion efficiency.

## Exact-source upstream observations

- [Addon tag/commit](https://github.com/appsinacup/godot-rapier-physics/tree/172c66f5a88bf1164c2b8cf2d775ed889edefd75), Cargo.toml: Rapier 0.35.1, Salva 0.10.0 declared, parallel feature includes Salva parallel.
- [Fluid2D](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/fluids/fluid_2d.rs): creation, radius, density, lifetime, effects, packed positions/velocities/accelerations, addition, deletion, spatial queries, space attachment and drop.
- [PhysicsWorld](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs): upstream rigid pipeline followed by fluid pipeline, which receives the collider and mutable rigid-body sets. The rigid solver runs in a dedicated pool; the fluid call is outside that explicit install. Actual Salva worker participation and reaction timing remain unmeasured. The selected production patches modify this upstream file; the binary must be characterized.
- [Fluid wrapper](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/fluid.rs): deletion is deferred; wholesale set schedules old particles for deletion before adding new particles. Avoid wholesale replacement in live space. A reset destroys its private space. Spatial queries may have a stale grid immediately after mutation; erase uses completed position-array indices.
- [RapierFluid](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/fluids/rapier_fluid.rs): each read getter synchronizes all three arrays. Avoid repeated per-particle reads; later measure narrow packed observation extension.
- The vendored Faucet2D uses real-time timers and a loose population cap. It is deliberately not used. Emission in this lab is charged to explicit simulated intervals. Refused or blocked emissions are not accumulated into a later burst.

## Scope and qualification requirements

The headless probe exercises the real extension class (no stand-in), paused readback, sixty explicit steps, gravity motion, count readback, pending deletion, reset and zero-fluid controls. The wheel option provides a candidate for paired dry/wet observation; it does not by itself pass mechanical coupling. Record failures and exact executable/runtime hashes. No numerical performance result is asserted until a run is collected. Test graphical compatibility and natural exit separately.

The current external particle ledger is in particles only, generation-local: observed count = external admissions - confirmed removals. Reset ends the old external-source generation; it does not transfer liquid to native cells. Density presets do not establish represented native mass. No hybrid save/load or conversion is implemented, and there is no hybrid launcher.

A subsequent exchange interface must reserve native quantity, admit particles at a generation-fenced frontier, explicitly retain ambiguous or deferred quantities, and only credit native cells after confirmed particle retirement. Native reabsorption must reserve capacity before retirement. Never equate count with mass: derive conversion from actual particle volumes and native quantity units, with residual accounting. Count-only admission receipts cannot establish identity-level transfer; investigate stable per-particle ownership and deletion results. Momentum is a separate approximate contract. No native cell, save format or production backend patch is introduced here.

Next gates: selected compiled runtime availability, physical dry/wet mechanical tests, buoyancy/piston/rotor controls, bounded native exchange, zero-fluid timing, actual particle and boundary population sweeps, Windows archive and fresh extraction. No Ready/merge or owner acceptance.
