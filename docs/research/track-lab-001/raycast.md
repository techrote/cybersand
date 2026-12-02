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

The clipped viewport uses actual physics-server poses, procedural belts, terrain, optional reported loads/traction requests and a four-second speed/slip history. The main loop admits at most eight 60-Hz steps per display frame. Sliders take effect through Apply and reset. The continuous candidate draws an unloaded nominal capsule at rest extension, with actual loaded contact samples drawn separately. Its outline is not a qualified deforming production belt and can extend below the terrain while the support model is compressed.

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
| `Space` | Brake while manual mode is active |
| Mouse wheel over stage | Zoom |

Pass user arguments after `--` for an actual graphical capture:

```text
<Godot 4.7> --path godot --audio-driver Dummy res://track_lab/evaluator.tscn -- --capture=<absolute.png> --quit-after-capture
```

Optional `--architecture=`, `--course=`, `--material=` and `--profile=` select the specimen. Capture occurs after 240 scripted ticks following settling; a physics failure is captured earlier and reported as an incomplete run. Screenshot requests under a headless display now refuse explicitly. A normal Windows graphical session or Linux Xvfb is required.

The initial evaluator passed parser and 12-frame headless startup checks. Its first headless capture attempt timed out without a rendered frame; the successor adds explicit refusal. The corrected scene passed **73 actual UI/physics checks**, including all five architecture handlers, five-cell travel, count restoration, fault indication, reset, explicit measurement labels and the micro profile's exact input boundaries. The graphical disturbance profile and unattended command/event path then ran sequentially through tick 320 with exactly zero final position, velocity and pitch differences. Both now consume the same `Scenarios.event` source: a downward 180 impulse and 300 pitch impulse at tick 300. The manual Campaign disturbance button uses that same impulse pair.

Actual **1920-by-1080 Xvfb/Mesa screenshots** of raycast and physical-wheel models were captured after 180 settling plus 240 scripted ticks and visually inspected. Both show the real neutral chassis, procedural belt, terrain, legible controls and live telemetry. Their capture reports contain no physics fault, and clean runs use the Dummy audio driver. Three later graphical processes were externally terminated with signal 9 before capture; their logs contain no model/script error. Those incomplete attempts do not qualify the other three renderings. The [graphical evidence record](evaluator-evidence.json) preserves source hashes, complete interaction results, capture hashes and limits; the principal's hosted qualification remains the final source-wide gate.

The later measurement-label revision distinguishes Command-relative slip, Measured wheel slip and Measured link slip, and adds the common command-speed error. It marks coasting and absent contact observations explicitly. The physical-model notes distinguish motor requests from unavailable measured tangential traction; the articulated view also marks per-contact requests unavailable. The two retained images predate this label-only revision; its interaction checks passed, while the final hosted screenshots qualify the final rendering.

`A`, `D`, `Q` and `E` enter manual mode automatically; `M` switches modes explicitly. Space supplies brake input while manual mode is active. Slip remains architecture-specific: the overlay and live values must be interpreted with each model's measurement flags. A cloud graphical run does not qualify physical Windows feel.


## Integration adapter and open qualification gates

The PixelTanks owner should retain the selected Rapier owner and call the chosen
model once per admitted fixed tick. The current `step(dt, command)` both samples
contacts and applies model impulses; its returned footprint is an observation
of that actuation. Do not apply the same returned force again. A future terrain
response callback must be introduced at an agreed sample/evaluate/apply boundary
inside the existing physics ownership model. There is no second scheduler or
independent world to integrate.

Pass normalized left/right commands and a bounded brake input. Existing common
qualification uses **binary brake 0/1**. Fractional brake blending is not yet
qualified consistently across candidates; continuous-footprint telemetry in
particular scales its belt demand by `1 - brake` while any positive brake uses
the braking force branch. The side-profile command remains the mean of left and
right. Separate planar Rapier trials qualify a different flat-ground steering
primitive; they are not combined yaw/suspension qualification of this model.

Distances are game cells. The focused 2-percent crawl demonstrates low-speed
motion; it does not by itself measure a short pulse followed by a precise stop.
The principal's `micro` profile adds 0.2-second forward/reverse pulses and binary
braking for that purpose. No accepted cells-per-metre conversion was provided,
so none of these values establishes centimetre-scale accuracy.

The neutral footprint fields must retain measurement flags. Positions, normals
and tangents are world-space observations; ray station/side IDs are not stable
terrain-feature IDs. Ray normal load and traction are modeled values. Physical
wheel/link normal impulses are observable, while measured tangential impulse is
unavailable through the selected callback. The common command-speed error is
comparable input-relative telemetry; each model's separate slip proxy has its
own belt-speed semantics.

### Static comparison and contact geometry

The ray candidate queries four station centers over a 30-cell mount span. The
continuous candidate queries 18 disjoint bins over a 39-cell rounded lower
profile, with per-bin stiffness normalized to the same four equivalent stations.
Its outer samples reach farther forward than the four station rays, reducing the
unobserved gap between a leading contact and the hull nose. Both use discrete
rays, rather than a swept continuous collision surface. A thin ledge can lie
between samples; a step can hit the hull before a sample reaches its upper face;
loss of all support makes the chassis fall under ordinary gravity. A dense
footprint does not itself resolve a vertical face or bridge an arbitrary gap.

The candidates also differ in bounded impact tuning: ray support caps total
normal load at six times weight and starts bump stops in the final 12 percent
of travel; continuous support caps it at four times weight and adds the bump
term after negative extension. The common nominal stiffness/damping and motor
budgets therefore do not make their complete suspension response identical.
The principal's baseline and shared bevel/tuning controls should determine the
selection; these implementations do not prove an architecture-independent law.

### Moving supports are integration blockers

Code review found the following cases outside the static proving-ground
qualification. They require a focused reproduction and correction before
admitting dynamic platforms, moving debris, off-center chassis or conveyors as
production support. No broad model rewrite was applied during comparison.

- **Tangential support motion can miss wake-up.** Both virtual models decide
  support wake-up from ray-extension changes. Let a chassis settle to sleep
  with its brake held on a broad flat support, then move that support sideways
  while keeping ray distances unchanged. No actual hull contact exists to
  guarantee solver wake-up. Observe sleeping state, pose-relative support
  speed and whether model impulses resume. A material/friction change at
  unchanged geometry needs the same explicit wake-up contract. The existing
  support-removal test only covers loss of geometric support.
- **Ray transport velocity assumes zero local COM.** The helper differentiates
  body-origin poses and then adds angular velocity using a contact-to-COM lever.
  For a rotating body whose COM is offset from its origin, those frames do not
  match. A four-cell COM offset and 0.6 rad/s rotation produce an omitted
  2.4-cells/s tangential term, by the rigid-body velocity relation. Reproduce
  with a zero-gravity independent support, two completed poses and nonzero
  custom COM; compare the helper against origin-displacement velocity plus
  the contact-to-origin angular term. The tested neutral chassis and reaction
  specimen both have zero local COM, so that test cannot cover this case.
- **Continuous support velocity uses a different observation phase.** Its
  chassis damper uses completed-pose differences, but a rigid support contributes
  direct-state endpoint velocity. A stationary-pose support with a nonzero
  integration-phase endpoint velocity can therefore enter damping as moving.
  The continuous helper also returns zero for a moving StaticBody conveyor.
  Exercise these separately; do not infer moving-support stability from a
  static terrain pass.

Both virtual candidates compute all contact requests before applying forces.
Their paired impulses are opposite vectors at the same world point, expressed
as offsets from each body's physics-server origin. That pairing preserves
linear and global angular momentum. The executed ray reaction specimen confirms
this limited invariant for its independent zero-COM platform; it does **not**
qualify the transport-velocity and sleep cases above.
