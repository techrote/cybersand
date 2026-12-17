---
title: PixelTanks track runs on yielding soil and traction control (TRACKED-GROUND-002)
status: Current
document-kind: guide
scope: How inclined track runs load native soil within the six-station seam, the support, bearing, riser and rigid-only rules, soft engagement, the optional traction control, persistence across architectures, and measured results including adverse ones
canonical-for: [pixeltanks-tracked-ground-002, pixeltanks-traction-control]
last-reviewed: 2026-12-17
related-documents: [pixeltanks-tracked-ground-003.md, ../audits/pixeltanks-tracked-ground-002/README.md]
---

# Track runs on yielding soil (TRACKED-GROUND-002)

The original controls were integrated in #1037. Historical source: #1033 `639534a29a1b676f4e016c15cf17098c2556405f` with #1030
`c2cfa764a478ec2487f0e2781d4459c83ea56010` merged (`d766ec5c`), then this change. GDScript
only. Native runtime `61ecbc46…` and Rapier `e2be5d38…` are unchanged, so no new runtime
delivery is needed. Runs and traction control are both **off by default**; stock handling
is unchanged with them off. Evidence: [record](../audits/pixeltanks-tracked-ground-002/README.md).

This answers the #1030 HOLD review. Two defects are reproduced and fixed. The Scout,
Mammoth and loaded-work claims are reconciled. The spring claim is qualified.

## 1. What #1030 got wrong (reproduced)

The [#1030 track runs](pixeltanks-tracked-ground-003.md) added inclined front and rear
contacts. They applied force in Rapier, but their rows stayed in `_approach_rows`.
`terrain.apply_raycast_fleet` received only the ordinary station rows. On the original
routes with runs on:

| Route | Run impulse on native soil | Share reaching terrain |
|---|---:|---:|
| Scout, Granular | 89% of 3,210 | 0 |
| Mammoth, Granular | 80% of 17,038 | 0 |
| Excavator, Granular | 71% of 19,217 | 0 |
| Scout, Owner Workyard | 36% of 4,405 | 0 |

The bank therefore never yielded under the runs. The runs also skipped three rules the
ordinary stations obey:
- the soil `support` stiffness multiplier;
- the damaged and lost end-station strengths;
- native hull-bearing suppression.

Scout's 148.9 → 440 depended on this.

A second defect affected persistence. `approach_run`, `approach_angle` and
`approach_reach` validated on sampled and linked definitions. Those architectures hold
the live value at 0, so capture wrote a differing 0, which restore then refused.

## 2. Bounded load and shear transfer

The native soil seam admits at most **six stations × two rows** per machine. Each station
row is one horizontal pressure patch. A row steeper than about 75° (|tangentₓ| < 0.25)
refuses the whole fleet batch. Adding rows is therefore not possible. A run is the end
of the same belt as its end station, so `raycast_track.gd::_fuse_approach_terrain` folds
the run into that station's row pair:

- **End station off soil:** the patch moves to the run's contact. The belt end on soil
  is then the station's only native footprint.
- **Both on soil:** one patch spans both supported contacts, so the footprint is longer
  and the pressure lower. It carries both loads. Slip, ground speed and belt speed are
  the load-weighted horizontal means. Contacts more than 24 cells apart vertically can't
  share a patch, because native scans 32 rows; that load is reported as unforwarded.
- **Physics unchanged:** Rapier impulses and the per-wheel observations stay as they
  were. `vehicle.raycast_contact_rows()` now returns these terrain rows, which equal the
  station rows exactly when no loaded run is on soil.

The rows never exceed stations × 2, and the left and right halves stay identical, as the
native pair check requires. Diagnostics report `approach_soil_forwarded`,
`approach_soil_unforwarded`, and the spanned and replaced row counts.

## 3. The run's own contact law

`_approach_sample` now follows the station rules:
- **Soft soil:** stiffness × native `support` (0.05–1).
- **Damaged end station:** 0.2 strength. A lost end station gives no run.
- **Hull bearing:** a contact inside the hull rectangle on native granular bearing bears
  nothing (`native_bearing`); the hull already bears there.
- **Near-vertical faces (over about 75°, any material):** no load (`near_vertical_face`).
  A run pressing on a riser only pushes the machine back; the stations and hull climb the
  edge. If a probe 3 cells along finds the surface continuing within 3 cells, the face is
  one pixel step of a slope and takes the slope's chord normal.
- **Rigid-only fallback** (`approach_terrain = "rigid"`): runs bear only on
  non-displaceable support. Native concrete and rock keep them.

## 4. Engagement and spring energy (qualified)

Turning runs on against a bank used to apply the full preloaded spring in one tick:

| Case | First-tick run load | First-tick pitch-rate change |
|---|---:|---:|
| Scout nose-up on the bank, no ramp | 645 (about 5.5× a static station load) | 0.34 rad/s |
| Driving on flat, no ramp | 278 | — |
| Bank, with ramp | 43 | 0.03 rad/s |
| Flat, with ramp | 18 | — |

The chassis energy change on that first tick was −43, so this is a **force step, not an
energy injection**. The later energy rise is climbing work. A passive spring returns what
it stores. Live toggles now ramp at 4 per second (about 0.25 s to full), and load then
rises smoothly over about 10 ticks. Construction and restore start at the stored strength,
so continuation is unchanged.

## 5. Optional traction control

On soil, physics traction is Coulomb (µ·load) and does not depend on slip speed. Native
excavation does: dose ∝ pressure × slip speed × time. A stuck track spinning at
30 cells/s digs itself in.

`traction_control` (0–1, raycast only) limits surplus spin using the slip
needed for the available traction (×1.25, plus 1 cell/s). On a grade or during
rollback this target can cross zero. The limiter now stays between zero and the
slewed belt demand, including on the rear run. The chassis can still slide.
Torque, power and grip limits remain in force. Actual pulling force can change.

Workshop commands for **Track runs** and **Traction control** apply to both
sections of an articulated crawler. Continuation preserves each section's own
saved strength, including older asymmetric saves. The next live command for
that control sets both sections together.

It is available as:
- a Workshop **Traction control** button beside **Track runs**;
- `vehicle.set_traction_control`;
- the definition key `traction_control`.

## 6. Historical results (one worker, 1024 × 512)

**Original routes, max x (final):**

| | Off | #1030 (bypass) | Coupled runs | Runs + traction control | Traction control only |
|---|---:|---:|---:|---:|---:|
| Scout, Granular | 148.9, overturns | 440 | 200 | **576** (37° peak) | 149, overturns |
| Mammoth, Granular | 145.9 | 205 | 184 | 162 | 156 |
| Centipede, Granular | 443.7 | 465 | 461 | 442 | 452 |
| Excavator, Granular | 122.3 | 118 | 120 | 119 | 122 |
| Scout, Workyard (forward, back) | 255 | 748, home | 638, home | **794, home** | 750, home |
| Mammoth, Workyard | 253 | — | 265 | **399** | 259 |
| Centipede, Workyard | 620 | — | 619 | 619 | 618 |
| Excavator, Workyard | 233 | — | 241 | 241 | 233 |

**Matched fixtures.** Each fixture is driven forward, then reversed up the far side (the
mirror, using the rear run), then crossed again over the deformed ground. F, R and 3 mark
each crossing; the number is the forward maximum x; ! means it overturned.

| | Off | Coupled | Rigid-only | Coupled + TC | TC only |
|---|---|---|---|---|---|
| Scout, sand 27° | 217! | ..3 264 | 228! | **FR3 511** | **FR3 480** |
| Scout, sand 37° | 205! | 218 | 217! | ..3 219 | 206! |
| Scout, hard 37° | 212! | **FR3 495** | FR3 495 | FR3 495 | 212! |
| Scout, hard 45° | 203! | 218 | 218 | 218 | 203! |
| Scout, steps 6 | FR3 514 | FR3 514 | FR3 514 | FR3 514 | FR3 514 |
| Mammoth, hard 37° | 207 | **FR3 337** | FR3 337 | FR. 336 | 206 |
| Mammoth, hard 45° | 203 | 212! | 212! | 211! | 203 |
| Mammoth, sand 27° / 37° | 214 / 206 | 243 / 213 | 230 / 189 | 228 / 218 | 220 / 211 |
| Mammoth, steps 6 | 359 | 356 | 356 | 355 | 356 |
| Centipede, all five | crosses all | crosses all | sand pass 3 fails | crosses all | crosses all |
| Excavator, all five | 165–195, no crossing | 173–202 | 173–197 | 173–202 | unchanged |

**Snagging and support.** Ticks with saturated suspension (a wheel bottoming or catching
an edge) fall from 17.9% to 0.5% on loose 27°, from 3.9% to 0.6% on hard 37°, and from
4.1% to 0.9% on steps. On hard 45°, ticks with a wheel against a wall face fall from
19.8% to 10%.

**Soil.** Coupled runs move more native soil on the loose ramps: 19,623 cells against
12,486 off. Traction control brings that down to 16,198.

**Cost.** The native and physics step averages 1.85 ms off and about 1.90 ms with
coupled runs, with or without traction control.

## 7. Reconciliation and limits

- **Scout.** The #1030 bank gain was largely the bypass. With honest coupling, runs
  alone give 200. Runs plus traction control give 576 on Granular and 794 on the
  Workyard, both exceeding #1030 with the soil really loaded. The updated
  `test_track_approach_runs` asserts both: runs alone pass the overturn point upright,
  and runs with traction control climb beyond x 200.
- **Mammoth.** It still stalls on Granular and on every loose ramp. Its rating limits it:
  F/W ≈ 0.27, against a 37° friction need of about 0.75. Runs carry it over hard 37°
  both ways.
- **Hard 45° (adverse).** Mammoth now **overturns** with runs, where it stalls upright
  without them. Scout stops at 218 upright: 45° exceeds µ = 0.95. The earlier 436
  depended on runs climbing vertical pixel risers.
- **Excavator.** It crosses none of these ramps in any mode; rating limited.
- **Loaded work.** The #1030 statement "loaded excavation is unaffected" covered only
  `test_owner_loaded_work`: one Excavator dig, carry and deposit cycle on the firm, flat
  Workyard pad with the brake latched while digging. Results:
  - coupled runs: 129 cells in 4,054 turns at a 0.140 rad peak, the same with or
    without traction control;
  - traction control alone: 4,076 turns;
  - off, from the #1030 record: 128 cells in 4,047 turns.

  Loaded climbing is not covered by that test. The ballasted Mammoth (4 units) in the
  matrix is the measured loaded case.
- **Not covered:** graphical play, Windows, the sampled and linked architectures (runs
  remain raycast-only), and owner acceptance.

## 8. Persistence

- **Definitions:** sampled and linked definitions refuse `approach_run`,
  `approach_angle`, `approach_reach`, `approach_terrain` and `traction_control`
  ("track runs require raycast_virtual"), so they can't be authored and then diverge.
- **Capture:** live `approach_run` and `traction_control` are written only when they
  differ from the authored default. Restore validates both.
- **Fresh-runtime continuation:** tested for raycast, linked and sampled
  (`test_track_runs_terrain.gd`). Capture, restore into a new runtime, 30 further turns
  and re-capture all hold. The live strength is preserved on raycast and is 0 elsewhere.
- **Old saves:** saves without the keys load as off.

## Reproduction

Tests: `res://tests/pixeltanks/test_track_runs_terrain.gd` (51 checks) and
`test_track_approach_runs.gd` (28). Routes use a diagnostic observer kept outside the
repository, with the protocol given in the record.

## Windows integration witness, 15 December 2026

Local source `eedaf2072e958c0065eb53f42c0d6a6bf1bf2cd0` plus the
test changes recorded alongside this note. Godot 4.7 stable on Windows 11,
TITAN RTX Compatibility. SHA-256 for the Windows executable
`b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`,
native `d13e5f03338d3b390bfa152883d163adaa896e4d39190978183b26784191e458`,
Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
Run Godot with `--path godot --script res://tests/pixeltanks/TEST.gd`
in a fresh user profile. No fixture timeout override. With `--headless`,
test_track_runs_terrain passed 51 checks, test_track_approach_runs 28
and test_terrain 129. With `--rendering-method gl_compatibility`,
test_workshop passed 40. Manual qualification also allows the exact
upstream codex/admit-tracks branch using the existing dispatch conditions.

The original tests on both 43484537 and the #1033 delivery failed one
terrain and five Workshop checks. Commit 4566404823 permits explicit
hydro requests on ordinary owners. The regression now distinguishes
absent, malformed and explicit components. The old placement point
mapped to y = -732.53 outside the viewport. The replacement uses visible
clear space. The authored mass of 6 carries 2 ballast. Mechanogenesis
operates strut targets with gravity unchanged. Check crouch, neutral chord,
release without retrigger and fresh Unweight extension separately.

In a separate desktop pass on 43484537, the ordinary Workshop placed one
crate on open ground and refused a duplicate at the same point. After Play,
pause and Save continuation, a fresh process reopened the crate, excavator,
Track runs and Traction control paused. Load readings resumed on Play.
This verifies one route. Owner handling acceptance remains open.

## Direction and articulated controls, 17 December 2026

Windows 11, Godot 4.7 stable, Rapier2D 0.35.2, Compatibility OpenGL
3.3 NVIDIA TITAN RTX 581.80. Source 3cf317b348 plus the GDScript and
test changes in this checkpoint. The Windows evaluator from 49937526805
supplied the runtime (artifact 17064547600, inner ZIP SHA-256
3804be3421696946f3f6493790876dbdc2c3df2a200c970b865d6a69f3a59ea1).
Run the following scripts under res://tests/pixeltanks with --script.
No per-test local timeout was set.

- Headless test_track_approach_runs.gd failed three assertions before the
  correction. After 120 braking turns and 600 turns at +0.65 on Granular
  (1024 × 512, one worker, both assists), Mammoth reported negative belt
  speed on 1,194 of 4,390 loaded side samples. Centipede omitted the live
  controls on its rear section and consequently on fresh restore.
  The corrected suite passed 40 checks, with 0 of 4,418 negative samples.
  test_track_runs_terrain.gd passed 51, test_tracks.gd 406 and
  test_owner_brake_water.gd nine.
- In an external forward/reverse check with both assists, Scout, Mammoth,
  Excavator and Centipede drove Granular and Owner Workyard for 120 braking,
  800 forward and 400 reverse steps (±0.65). No loaded main belt opposed
  steady demand after allowing 60 forward and 110 reverse steps for slew.
  Power stayed within the rating per driven section. Mammoth and Excavator
  still stalled on Granular. A separate fixed-power gearing comparison
  helped some heavy vehicles but hurt Scout. Stock ratings are unchanged.
- A scratch variant of test_owner_loaded_work.gd enabled both controls.
  Before and after, it captured 129 cells in 4,054 turns at 0.1401 rad
  peak pitch. The graphical test_workshop.gd passed 34 checks and
  test_owner_workshop_work.gd passed 12 with 128 cells in 5,497 turns.
  The first Workshop invocation used headless mode and was stopped at the
  draw wait. The first work test refused missing scenario arguments. Use
  graphical compatibility and pass the work test
  `-- --pixeltanks-world=owner_workyard --pixeltanks-canvas=1024x512 --pixeltanks-vehicle=excavator`.
  Manual owner handling acceptance is outstanding.
