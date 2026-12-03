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


## Actual-engine frozen-World exchange specimen (unqualified)

`godot --headless --path godot res://experimental/salva_flow/hybrid_probe.tscn`

The isolated specimen uses the selected CyberNativeCellWorld diagnostic interface, not a synthetic grid. The native World is frozen and private. It uses 4x4 full-Water tiles, measured integer native quantity, one Salva particle at a time and a nominal spatial scale of 3 physics pixels per native cell (12-pixel particle pitch). This is not a calibrated particle volume or a live pressure boundary.

Both representations have a single serial owner. A checked native debit is read back before particle creation. The quantity is held in escrow until admission is observed. Deletion is marked, the explicit step is advanced, particle retirement is observed, then an exclusively reserved empty native tile is filled. The target is prechecked against stored material and body masks. Negative capacity, empty source and non-Water occupancy controls and three bidirectional exchanges are registered. Partial or ambiguous failures stop the specimen and retain original receipts; no rollback or live-generation recovery is claimed.

The source and destination APIs in `cyber_native_cell_world.cpp` are experimental fill/erase APIs and book native edits as external. They are not transactional or safe for arbitrary mixed-material rectangles. Their use is deliberately restricted to the private checked fixture, with exact total/region readbacks, no native ticks, no chemistry, no pressure overfill and no concurrent owner. Escrow is an experimental quantity representation, separate from the native quantity ledger. A future live implementation requires a native transactional transfer interface, reservation lifecycle, explicit identity-level backend receipts, mass/volume calibration, physical momentum treatment and persistence/recovery. No hybrid launcher is provided before actual execution and qualification.


## Portable evaluator path

The Windows workflow assembles a candidate only after both exact-source Windows probe receipts pass, stages committed project files and verified redistributables, seals the immutable inventory, then downloads and extracts the candidate in a separate job. The extracted CMD launchers must complete headless and graphical fluid smoke and ordinary Workbench smoke before it is qualified for physical evaluation. Candidate artifacts are not qualified merely by upload.


## Retained executed evidence (2026-12-03)

- 47226391331 / f16e32a4: Linux hybrid PASS, 8160 native integer units initially and finally, 4080 nominal per particle, 6 transfers, 3 refusal controls, 20 invariant observations, final particle and escrow zero. Native frozen. Windows blocked by console/GUI identity comparison. Linux workshop invalidated by HUD formatting error. Original receipts retained.
- 47227016614 / 5898e8ac: headless 12/12 Linux and 12/12 Windows PASS. Includes 0/64/128/256/512/1024/2048 basin, 0/64/128 rotor, frozen exchange and paired rotor reaction. Dry rotor 0 rad/s, wet 64/128: Linux -2.5764/-2.1085 rad/s; Windows -2.5763/-2.2606 rad/s. Actual fluid-driven rotation under matched dry control, not energy qualification. Linux 2048 step+flush p50/p95/max 1.155/7.330/8.176 ms; Windows 2.671/14.515/17.477 ms; 60 physical steps per process, 1 simulated second. Not total graphical or native-coupled cost. Graphical probes internally completed but failed strict log gate on unavailable ALSA/WASAPI devices; subsequent hosted route explicitly selects Dummy audio. No renderer acceptance from those failed runs.
- [Initial retained run](https://github.com/techrote/cybersand/actions/runs/47226391331)
- [Corrected headless run](https://github.com/techrote/cybersand/actions/runs/47227016614)

Physical owner qualification remains outstanding.
