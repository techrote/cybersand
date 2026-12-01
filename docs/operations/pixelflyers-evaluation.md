---
title: PixelFlyers Windows owner evaluation
status: Current
document-kind: guide
scope: PIXELFLYERS-AEROGENESIS-001 owner evaluator
canonical-for:
  - pixelflyers-owner-evaluation
last-reviewed: 2026-12-01
related-documents:
  - pixelflyers-programme.md
  - ../systems/pixelflyers.md
---

# PixelFlyers owner evaluator

**Draft/HOLD. Owner physical Windows evaluation is required before acceptance.**
The manifest records the exact source commit and native DLL hash. Automated
headless or virtual-renderer checks do not establish desktop quality on Windows
11, Ryzen 5 5600X, TITAN RTX or a 1920 × 1080 display.

## Start

A GitHub Actions artifact download contains the distribution ZIP named
`CyberSand-PixelFlyers-<commit>-Windows.zip` and its checksum record. Extract that
distribution ZIP into a writable folder using Windows Explorer, then double-click
**Start PixelFlyers.cmd**. The launcher verifies the sealed files,
imports the bundled project with bundled Godot 4.7, and opens PixelFlyers with
Compatibility rendering and the Safe render thread. Keep the folder together;
no separate Godot installation or developer commands are required.

AEROLAB starts paused. Press **P** to fly. **Flight Physics Lab…** opens aircraft,
environments, material experiments, measurements and bounded recording. **F2**
returns to feature selection and closes the current owner. The flight status line shows actual speed, altitude above the canvas bottom, mass, cargo and active controls. The destination chart shows observed position, camera extent and authored landmarks; it does not claim terrain clearance or a live terrain map. The inherited flyer
fleet remains accessible through the original Workbench.

## Controls

| Action | Binding | Behaviour |
|---|---|---|
| Thrust | W / Up | Forward body force for fixed wings; upward body force for hovering craft |
| Reverse | S / Down | Supported by hovering craft; no reverse engine on gliders |
| Rotate | A/D or Left/Right | Bounded planar torque |
| Pump | Left Ctrl | Additional gravitational loading without changing inertial mass |
| Unweight | Space | Reduced gravitational loading; simultaneous Pump/Unweight is neutral |
| Brace | Left Shift | Bounded angular damping |
| Boost | F | Propulsion boost with duration and cooldown |
| Ballast | B | Cycle actual ballast through a safe reconstruction |
| Trim | Q/E | Temporary aerodynamic trim; persistent trim is in the Lab |
| Drop weight | G | Detach actual onboard ballast at its existing rack; overlap, obstruction and capacity limits can refuse release |
| Airbrake | R | Increased drag; reset remains available through the UI |
| Flaps | T | Change lift and drag coefficients |
| Dispense | V | Transfer onboard material to available World cells |
| Collect | C | Collect eligible whole cells at the lower outlet |
| Pause | P / Escape | Release held input and pause the actual owners |
| Single step | . | One completed simulation step while paused |

Controls are contextual to PixelFlyers. Text entry and application focus loss
revoke input. Release flight keys before resuming. Assistance applies bounded
forces and torque. The two-dimensional model has no independent roll, yaw or
banking turns.

## Aircraft and worlds

WISP and HELIX use thrust-driven flight. ALBATROSS, STRATUS, ICARUS and ZEPHYR use
separate wing and tail forces. KESTREL, ATLAS-AIR, NIMBUS and PELICAN use a lumped
lift approximation. ZEPHYR has no propulsion. HELIX and ATLAS carry sand; NIMBUS
and PELICAN carry water. ICARUS exposes material-change experiments.

PELICAN uses bounded native buoyancy and resistance sampled from actual Water,
with broad material floats. Its wing and float geometry affect those measurements.
A powered water exit is a controlled force witness, not certification of a
conventional seaplane takeoff, flooding model or realistic hydrodynamics.

ICARUS has an explicitly experimental GypsumBoard wing region for existing native
Fire-reaction experiments. Environmental structural reactions are opt-in; ordinary
fire contact does not silently enable destructive experiments. Lab repair and
refill are explicit authoring actions.

SKYLINE, STRATOS, VELOCITY RANGE, TEMPEST, AEROLAB, ARCHIPELAGO and RELAY contain
actual authored materials. Labels show **height × width**. Principal targets are
**1024 × 8192** and **2048 × 4096**. **2048 × 8192** remains a stretch workload,
not an unconditional performance guarantee. Camera visibility does not determine
whether physical simulation is relevant. KESTREL starts a newly created flight
with wider framing; the toolbar's zoom and camera controls remain available.

## Physical evaluation

- Fly WISP. Compare response, inertia, flicker, spawn delay and camera against the
  inherited flyers. Test focus loss and pause while holding every flight control.
- Fly ALBATROSS and ZEPHYR. Inspect airspeed, lift, drag and gliding. Compare lumped
  and distributed models from matching starting conditions.
- Exercise Pump, Unweight, Brace, Boost, ballast, trim, flaps and airbraking.
- Select wind, thermals and storm fields. Observe relative airflow and forces.
  These sparse analytic fields are authored approximations, not CFD or a
  temperature-driven compressible atmosphere.
- Traverse SKYLINE at 1024 high × 8192 wide and STRATOS at 2048 high × 4096 wide.
  Inspect terrain seams, contact availability, reversals, vertical travel and
  camera framing. Record frame hitches separately from semantic simulation rate.
- Remove ICARUS wing material and separate its tail. Inspect visible cells,
  colliders, mass, centre of mass, inertia and aerodynamic response. Removed
  material stays in an explicit outbox until a World cell can accept it.
- Dispense NIMBUS water in RELAY. Observe actual material reactions and cargo
  accounting. Try collection at a reservoir; blocked writes must not consume cargo.
- Land, recover and test water contact in ARCHIPELAGO. Record observed behaviour
  without treating it as completed seaplane qualification.
- Paint the world through Workbench and fly through the modified terrain.
- Save a flight material snapshot, close and reopen it, and inspect damage,
  payload, atmosphere, position and rigid motion.
- Run Lab presets and export a bounded measured record. Keep both successes and
  failures. The presets use actual runtime systems and are not proof of success.

## Persistence

Ordinary **Save start** keeps authored-start semantics. For the current flight,
open **Flight Physics Lab → Flight deck**, choose a snapshot name, and click
**Save current flight**. Wait for the saved status before using **Reopen named
flight**. Reusing a name replaces that named snapshot; choose a new name to
keep another experiment. The flight snapshot pauses, waits for native
acknowledgement, captures current stored material IDs, and saves aircraft
geometry, ownership ledgers, atmosphere, rigid motion and resources. Held controls are excluded. The World baseline preserves material
identities, but excludes fractional fluid quantity, overfill, airborne parcels,
cell velocity, pressure, temperature, reaction timers and solver history. Water
cells restart at the selected policy's initial fill. Aircraft cargo remains
accounted; complete World fluid quantity is not conserved across a saved-file
reopen. This is a reconstructible material snapshot, not a bit-identical
continuation checkpoint.

Structural changes use the existing retained-World ownership boundary. Laboratory
repair/refill, replacement and reset are explicit authoring sources or sinks;
they are not conservation claims across a reset. Normal collection, release and
removed-material transfer have separate accounting and retain blocked material.

## Diagnostics

**Verify Package.cmd** verifies the sealed deliverable. **Collect Diagnostics.cmd**
creates a local ZIP containing source identity and available runtime/import logs;
it uploads nothing. Add exported Lab JSON and physical Windows observations when
attaching results to the Draft PR.

Report the package commit, environment, canvas, aircraft, model, weather and exact
steps. Distinguish valid aerodynamic or structural failure from missing terrain,
NaNs, hangs, stale geometry, duplicated material or presentation defects. Neither
a downloadable package nor green CI constitutes owner acceptance or authorizes a
mainline merge.
