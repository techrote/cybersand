---
title: TRACK-LAB-001 raycast and virtual traction evidence
status: Current
document-kind: research
scope: Opt-in raycast model, source-bound cloud controls, retained failures and graphical evaluator
canonical-for: [track-lab-raycast-evidence]
last-reviewed: 2026-12-01
related-documents: [../../operations/local-build-and-validation.md, ../../reference/status-and-roadmap.md]
---

# Raycast suspension and virtual traction

**Implemented research candidate / Draft-HOLD.** The [model](../../../godot/track_lab/models/raycast_track.gd) runs a real Rapier chassis against actual terrain queries. Focused qualification passed **79 checks over 7,928 manually admitted physics steps** on Linux, Godot 4.7 official and the repository's selected repaired Rapier 0.35.2. The [evidence](raycast-evidence.json) binds exact model/test/bridge hashes and runtime identities to the complete observed result. Physical Windows feel and the final PixelTanks integration decision remain separate. The principal's common comparison owns the architecture ranking.

The executor became unavailable after execution. The final test was reconstructed byte-for-byte from published source plus retained edits: SHA256 `f982bdd2f669d87b89ec9f939048ac34f86734cdedbc1e27804859718fda7ae5` matches the hash measured before the outage. The evidence JSON reproduces the complete retained tool report; the original local JSON file bytes were not available during recovery. Fresh hosted qualification should preserve its own raw files.

## Mechanical model

Four rays support the common 40-by-10-cell, six-mass chassis. This model owns no additional rigid body or joint. Stations span 30 cells; each queries 10 cells of travel plus a 4.5-cell visual wheel radius. Spring rate 110 and damping 16 are per station, with seven-cell unloaded extension. These are authored game parameters, not calibrated SI machinery.

Normal force is a unilateral spring/damper estimate. It cannot pull the chassis toward terrain. Each station has a six-times-static-load cap; a bounded bump stop adds stiffness over the final 12 percent of travel. Contact normals must have at least 0.25 upward alignment in the gravity frame. Rotating the chassis therefore cannot turn wall/ceiling contacts into adhesive support. The ordinary physical hull collider remains active.

The common side-profile control maps `(left + right) / 2` to longitudinal belt demand. Original left/right commands remain in every row. Opposite commands give zero longitudinal demand; this side profile does not manufacture yaw. The principal's separate planar fixture qualifies differential steering.

Traction is bounded by local `mu * normal_load`, a shared 220-force budget and an 8,000-power budget. Power accounting uses the larger of virtual belt demand and contact speed, including a conservative allowance for slipping belt work. There is no independently simulated belt inertia or engine spool. Zero input coasts. Braking uses bounded relative-motion feedback and a gravity-tangent term; terrain beyond friction/brake authority still permits sliding.

All contacts sample pre-command state before impulses are applied. An independent dynamic support receives the opposite impulse at the same world point. RIDs, nodes and the physics step remain with the existing main-thread owner. This model adds no scheduler or cellular law.

## Contact-footprint and slip handoff

Every physical ray yields left/right half-load rows, including explicit unloaded rows. Four rays produce eight rows with position, normal, tangent, authored footprint extent, station/side identity, original commands, belt demand, contact speed, slip, normal load, requested traction, applied traction and suspension extension.

Normal load is labelled `unilateral_spring_estimate`, never a measured solver impulse. Belt speed is a virtual command or free-coast estimate. The footprint is an authored quadrature area, not a resolved soil contact patch. `relative_speed` retains solver-endpoint relative velocity; `transport_relative_speed` comes from consecutive rigid poses. Consumers must preserve these distinctions. No terrain compaction, excavation or displacement is implemented.

## Executed controls and useful negative specimens

The focused [test](../../../godot/track_lab/tests/test_raycast_track.gd) uses the shared geometry/motor parameters with an explicit separate `mu = 0.8` control coefficient. Its results must not be silently mixed with the principal's rock coefficient of 0.9.

| Specimen | Actual pinned Linux result |
| --- | --- |
| Settled flat chassis | Position `(100, 168.1266)`; actual sleeping body; zero final velocity |
| Four seconds of full drive | Final x `246.8423`, from x `100`; contact-driven motion |
| Two-percent crawl, 240 ticks | `3.5871` cells travelled; `0.9154` cells/s final speed |
| Braking after full drive | Final longitudinal velocity `0.00367` cells/s |
| Gentle 10-percent slope hold | Exactly zero pose drift over 600 held-brake ticks |
| Brake release on slope | `29.9518` cells downhill over 120 ticks |
| Vertical wall / ceiling | Four actual rays rejected in each; zero support or propulsion |
| Zero grip | No propulsion; near-100-percent reported slip |
| Airborne drive | No support or propulsion; ordinary gravity remains active |
| Dynamic support reaction | Linear momentum residual `9.83e-7`; angular residual `0.000244` through integration |
| Four-cell step | Cleared; final x `387.3445` after 600 driven ticks |
| Twelve-cell step | Did not clear; final x `139.8269`, near-100-percent slip |
| Twenty-cell step | Did not clear; final x `139.8270`, near-100-percent slip |
| Two-cell ledge between rays | Hull perches at y `175.0007`; zero ray contacts and zero driven progress |

The tall-step and thin-ledge failures are retained limits. Four sparse queries do not recognize every place the hull can touch. A vertical front face can arrest the hull before its front ray reaches the upper surface. No hidden step-up teleport, upward impulse or extended look-ahead cast changes these outcomes.

The thin-ledge witness records two actual solver contacts during landing. Later contact readback on the sleeping body is zero. The initial observer incorrectly required a positive sleeping readback and failed. The corrected observer retains the peak actual landing contacts, final sleeping readback and unchanged no-traction outcome together.

## Suspension phase and sleep correction

The first implementation used solver-endpoint velocity for damping and an instantaneous stopping impulse for braking. Its flat chassis reached an unchanged pose with approximately `+0.9743` cells/s reported post-step vertical velocity. That was the observed support-kick/gravity-integration phase, not visible pose drift. It defeated the original velocity-based sleep admission and produced oscillatory braking.

Replacing `body_apply_impulse(force * dt)` with `body_apply_force(force)` at the same owner boundary gave identical poses and velocities on the pinned backend. This negative control is preserved. No bridge/backend change was justified.

The corrected damper observes consecutive rigid-pose motion. Braking uses the same transport-relative observation with finite gain. Raw endpoint velocity remains available for inspection and slip semantics. Sleep is explicitly admitted after 120 quiet ticks only when pose motion, force balance and torque balance meet the bounds. Changed support, drive, brake state or bounded damage wakes the actual body. Removing actual ground makes the sleeping chassis fall. No driven transform or linear-velocity assignment produces these results.

## Damage and lifecycle

Lost wheel removes the front support station. Damaged suspension reduces that station's spring/damper strength to one fifth. Thrown belt removes traction while road-wheel support remains. Reduced grip scales local friction by 0.35. These are bounded laboratory interventions, not a vehicle-destruction system.

Shutdown releases finite query/observation state. The principal owns body destruction, bridge retirement and reconstruction. Graphical repair uses fresh reset so a damaged assembly is not silently reused as an intact comparison.

## Common graphical evaluator

Open [evaluator.tscn](../../../godot/track_lab/evaluator.tscn) with the selected project runtime. It begins paused after 180 settling ticks. Architecture keys 1–5 reconstruct the same selected course, material and tuning. The visible side-profile limitation distinguishes this view from the separate planar steering test.

The clipped viewport uses actual physics-server poses, procedural belts, terrain, optional reported loads/traction requests and a four-second speed/slip history. The main loop admits at most eight 60-Hz steps per display frame. Sliders take effect through Apply and reset.

Unloaded extension is displayed and constrained to `min(7, 0.7 * travel)`, so five-cell travel selects valid 3.5-cell extension. The common wheel selector offers two, four or six stations. The articulated reference explicitly locks to four physical wheels and 32 links; the other models' count preference is retained when switching back. These UI corrections do not change model source.

| Control | Action |
| --- | --- |
| `1`–`5` | Select architecture and reconstruct matched conditions |
| `P` | Pause or resume |
| `R` | Fresh reset with current parameters |
| `M` | Switch manual/scripted input |
| `A` / `D` | Reverse / forward longitudinal command |
| `Q` / `E` | Left / right individual track command |
| `Shift` + `Q` / `E` | Reverse the selected track |
| `Space` | Brake |
| Mouse wheel over stage | Zoom |

Pass user arguments after `--` for an actual graphical capture:

```text
<Godot 4.7> --path godot res://track_lab/evaluator.tscn -- --capture=<absolute.png> --quit-after-capture
```

Optional `--architecture=`, `--course=`, `--material=` and `--profile=` select the specimen. Capture occurs after 240 scripted ticks following settling; a physics failure is captured earlier and reported as an incomplete run. Screenshot requests under a headless display now refuse explicitly. A normal Windows graphical session or Linux Xvfb is required.

The initial evaluator passed parser and 12-frame headless startup checks. Its first headless capture attempt timed out without a rendered frame; the successor adds explicit refusal. Corrected UI bytes and actual rendered screenshots await the principal's hosted graphical qualification. Physical Windows feel remains owner-dependent.
