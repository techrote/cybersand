---
title: Machinery Lab cranes and articulated tools
status: Current
document-kind: reference
scope: MACHINERY-LAB-001 additive machinery prototypes and cloud qualification
canonical-for: [machinery-lab-cranes-and-tools]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-equipment.md, ../../systems/pixeltanks.md]
---

# Cranes and articulated tools

**Research / Draft-HOLD.** The selected repaired Rapier 0.35.2 backend and the
existing main-thread bridge remain unchanged. The machinery laboratory consumes
the GENESIS equipment owner pinned at `170a962f5f89a31f16fed8eb39b0db1f69643926`.
It does not create another physics scheduler or copy the native material owner.
Owner physical Windows qualification is unavailable to this mission.

## Components and ownership

[crane_tools.gd](../../../godot/scripts/machinery_lab/crane_tools.gd) provides four
small optional components. The host registers their returned bodies with its
existing bridge and calls `advance(input, delta)` once before the admitted step.

| Component | Additional moving bodies | Permanent joints | Representation |
|---|---:|---:|---|
| Telescope | 1 | 2 grooves | Physical carriage moving along a finite rail |
| Ballast | 1 | 2 grooves | Three-unit counterweight; default travel -18 to +18 cells |
| Turret azimuth | 1 | 1 pin | Top-view planar rotary fixture with zero gravity |
| Turret elevation | 1 | 1 pin | Side-view rotary fixture under configured gravity |

An optional independently owned tool/payload adds one pin and no owned body.
Azimuth and elevation are separate labelled two-dimensional specimens. They do
not claim simultaneous three-dimensional yaw and pitch.

The telescope and counterweight use two guide anchors separated longitudinally
along the rail. A measured development failure showed that merely separating
parallel guide anchors transversely left weak rotational leverage: a two-unit
payload produced 0.129 radians of carriage twist, and the unchanged 0.12-radian
reconstruction limit correctly refused that pose. Longitudinal anchors at
minus/plus three cells fix the mechanism; no reconstruction limit was widened.

[crane_fixture.gd](../../../godot/scripts/machinery_lab/crane_fixture.gd) is the
shared graphical/test apparatus. It creates a private `World2D`, real bodies,
camera and optional floor/payload. Its `crane` selector instantiates the existing
GENESIS three-link boom/jib/hook and actual independent payload pin. It does not
reimplement the crane. A fixed reaction frame is the fixture default and is
reported in every observation; moving-base options are explicit.

## Public interface

`configure(chassis, specification, generation, space)` admits one component.
`bodies()`, `body_sizes()` and `collision_rects()` expose the same narrow body
registration pattern used by PixelTanks. `advance()`, `observation()`,
`capture_state()`, `can_restore_state()`, `restore_state()` and `shutdown()`
separate control, detached values, reconstruction and ownership retirement.

The shared fixture exposes `setup(parent, kind, options)`, `step(input)`,
`observation()`, bare-tool `capture_state()` / `restore_state(state)`, and
`shutdown()`, plus its `viewport`, `chassis`, `machine` and
optional external `payload`. Options include fixed frame, floor, gravity,
payload mass/dimensions/COM, lifetime generation and bounded component spec.
An optional real pedestal, custom chassis size and outboard telescopic boom
support matched free-platform stability experiments. The outboard apparatus
explicitly raises its moment admission limit to 60,000 model units; this is a
labelled experimental load and does not change ordinary component defaults.
The fixture alone advances its private bridge; components never advance it.

## Actuation and manoeuvres

All target changes use finite rates. Slider default speed is 18 cells/second;
rotary speed is one radian/second. Rotary limits default to -1.3 through +1.3
radians. Default force/torque budgets are 3,500 and 24,000 model units, with a
30,000-unit sampled power budget. Power uses the measured speed before applying
the impulse (`force × speed` or `torque × angular speed`); it is not a rigorous
bound on discrete kinetic-energy change, particularly from rest. Applied
impulses are reciprocal internal forces or
torques. Model quantities are not calibrated SI hydraulic ratings.

| Input | Physical operation | Disposition |
|---|---|---|
| `actuator`, or slider `trim` | Move the finite target; released input holds it through capped effort | PRODUCTION CANDIDATE for this component envelope |
| `pump` | A 0.25-second 1.5x rated actuator/power burst, with a one-second retrigger interval | EXPERIMENTAL pressure/effort interpretation |
| `unweight` on ballast | Move the physical counterweight toward the negative rail endpoint | EXPERIMENTAL support-load redistribution; total weight is unchanged |
| `kick` on a slider | At most an 18-unit reciprocal impulse, with a 0.85-second retrigger interval | LAB/EXPERIMENTAL actuator pulse |
| `drop_weight` | Retire the actual rail joints; retain the same mass, body and velocity; restore carrier collisions | PRODUCTION CANDIDATE ownership primitive |

These controls never change global gravity, per-body gravity scale, inertial
mass or operating transforms. The inherited GENESIS gravity-modulation actions
are a separate existing experiment and are not relabelled as these internal
machinery actions. Dropping a weight above the carrier can leave it resting on
the carrier; moving it to a suitable release position is part of the operation.
It is not an automatic recovery or disappearance command.

Applied effort is measured from the actual commanded impulse. It is not the
solver's full constraint reaction. Hosted timing includes component control and
the selected Rapier step; it excludes percentile summarization. Sample history
is bounded to 3,600 entries and percentile summaries refresh every 60 steps.

## Tool attachment and load envelope

`attach_tool(target, {id, socket}, generation)` requires a live independently
owned rigid body in the same space, the current lifetime generation and sockets
within two cells. The local socket offset is bounded to 64 cells. An explicit
process-local weak claim prevents two of these component owners from attaching
the same body. Release removes the pin, claim and temporary collision exception;
it never destroys or transfers ownership of the payload.

The new component's default attachment limit is four model mass units. Its
additional gravitational moment limit is 24,000 about the mount, the COM lever
is bounded to 128 cells, and target/implement gravity scaling must agree. These
conditions are rechecked while attached; exceeding them releases the actual pin
with `load_envelope_exceeded`. Admission refuses excessive mass, leverage,
nonfinite geometry, stale generation and distant sockets. Explicit larger
authoring limits remain experimental; a higher numerical capacity is not
qualification of larger loads.

This guard does not change the GENESIS crane. Its unsupported overloads remain
visible in the comparison corpus below.

## Reconstruction and teardown

State contains kind, geometry, target, released status and finite public body
poses/velocities/masses. It does not contain RIDs, native solver caches, claims
or held controls. The host restores the chassis first. Before any mutation,
reconstruction validates schema/types, exact rail/angle geometry, mass,
bounded numeric fields and plausible connected-body geometry. A finite pose
1,000 cells away is refused just as a nonfinite velocity is refused.

External tool attachments deliberately release on reconstruction. The external
body survives and may be explicitly reacquired. A detached ballast remains the
same owned body; an already detached instance cannot restore an attached state
without a fresh owner. Constraints retire before owned bodies. Shutdown is
idempotent and does not free external payloads.

The bare fixture's snapshot additionally preserves its owned chassis position,
angle, linear velocity, angular velocity and mass, along with the machine state
and completed semantic ticks. It validates chassis dimensions, inertia, COM,
gravity scaling and frozen status against the newly authored apparatus. The
format contains portable values and no body IDs, RIDs or solver caches.
Compound outboard-boom specimens, independently owned fixture payloads and the
GENESIS crane are outside this narrow contract; capture refuses those fixtures
instead of silently discarding their bodies.

`restore_state()` requires a freshly set-up compatible fixture. It rejects an
operated fixture or a candidate already restored. The host builds this candidate
and swaps it into the UI only after success. An optional explicit chassis frame
in the component's `can_restore_state()` permits validating the complete saved
linkage before either body changes. Admission restores the chassis first, then
the tool, and refreshes the selected bridge's public-state cache without taking
a simulation step. Bodies resume awake; timing windows and solver caches start
fresh. Invalid state leaves the candidate's bodies, mechanism and clock intact,
and the original live fixture remains untouched.

An additional development run of the focused suite, with the persistence delta
to checkpoint `485babcc`, completed **289 checks and 13 result rows** without
failures, script errors or warnings. All four bare-tool kinds saved at tick 60,
continued their original owner to tick 180, restored into a fresh private space
at tick 60 and continued to tick 90. The ballast chassis had physically moved
4.69342 cells after the save; its saved pose, velocity, spin and mass were
recovered with its mechanism. Each kind refused six malformed snapshots without
mutation: nonfinite chassis velocity, changed mass, disconnected chassis,
disconnected tool, fractional clock and incompatible frozen state. The test
also refuses in-place rewinds and repeated candidate restoration, checks bridge
cache refresh, and verifies retirement of the original viewport and both bodies.

## Executed cloud evidence and retained failures

The focused [actual-Rapier suite](../../../godot/tests/machinery_lab/crane_tools.gd)
ran with Godot 4.7 stable and Rapier 0.35.2 on cloud Linux on 2026-12-01. Its
development execution and post-executor-restart repetition completed
**171 assertions and all 12 declared result
rows**, without failures or script errors. The suite requires its complete case
count and assertion floor, preventing a GDScript early-return error from being
mistaken for successful testing. Final source-bound campaign evidence remains
the integration owner's responsibility.

The suite exercises bidirectional reach/limits, capped effort, holding,
sleep-to-command wake, public-state reconstruction into fresh private spaces,
atomic malformed/disconnected-state refusal, actual tool loading, duplicate
claims, overload release, identity-preserving drop and twelve repeated
create/operate/retire cycles. Including fresh reconstruction cases, it creates
and retires 27 private apparatus spaces. The free counterweight experiment
measured zero linear-momentum residual immediately after its reciprocal Kick;
all thirteen model mass units remain present after Drop Weight.

The crane comparison varies actual dimensions and COM as well as mass. It uses
a fixed reaction frame, 600 attached steps and 90 released steps per case:

| Payload mass | Dimensions | Local COM x | Lift | Maximum hook error | Mean holding error | Disposition |
|---:|---|---:|---:|---:|---:|---|
| 0.5 | 4 × 4 | 0 | 13.58 cells | 0.00175 cells | 0.01145 rad | Candidate within measured fixture |
| 1 | 6 × 4.2 | 1.5 | 13.03 cells | 0.00108 cells | 0.02485 rad | Candidate within measured fixture |
| 4 | 12 × 8.4 | -4 | 10.03 cells | 0.01638 cells | 0.07264 rad | Candidate within measured fixture |
| 12 | 20 × 14 | 7 | 10.82 cells | 0.91344 cells | 0.97134 rad | REJECT for controlled holding |
| 40 | 28 × 19.6 | -10 | 0.75 cells | 2.43238 cells | 0.64188 rad | REJECT for holding and hook integrity |

The original second execution failed the **unchanged two-cell hook limit** for
the 40-unit case. The executor restart erased the temporary original raw file;
the recovered repetition reproduces the same negative oracle in retained
mission evidence. The current corpus still records
`two_cell_hook_acceptance: false`. It is not promoted by a relaxed threshold.
The 40-unit actuator saturated on all 600 attached steps; the 12-unit case
saturated on 391. Both remained finite and retained their external payloads,
which subsequently fell when deliberately released.

These experiments do not qualify unrestricted payloads, general mobile-crane tipping,
all terrain, three-dimensional turret motion, owner handling feel or native
cellular excavation. The recovery lane owns loaded support comparisons; the
excavation lane owns native material custody. The additive telescope, attachment
and ballast primitives remain separately consumable by the integration owner.

## Physical ballast stability and sustained operation

The separate [stability and soak suite](../../../godot/tests/machinery_lab/ballast_stability_soak.gd)
adds a freely moving four-body, five-joint platform on a 24-cell-wide rigid
pedestal. Chassis mass is ten, counterweight three, telescope 0.75 and external
payload four, for a constant 17.75 model mass units. The telescope extends
40 cells and the physical ballast travels to either end of its -18/+18-cell
rail. Only the sign of counterweight motion differs between the matched
prepared cases. Each moves the ballast for 120 steps, settles for 180, then
attaches the same real load and operates for 720 steps at 60 Hz.

The first cold-loaded trial started with the load already attached and moved
the ballast afterward. It exceeded the preregistered 0.15-radian peak-tilt
limit despite ultimately recovering. Both this failure and the distinct
prepared-before-load protocol remain executable; the suite emits a separate
`cold_loaded_stability` row whose unchanged `peak_tilt_acceptance` is false.
Testing the preparation protocol does not relabel the cold-loaded result as
acceptable. Raw first, prepared and final trial records are retained with the
mission evidence, subject to the integration owner's final source-bound
campaign packaging.

The final development run completed **50 checks and all six rows**, with no
failures or script warnings/errors. Terminal JSON and the separately written
result agreed exactly. This is the follow-up source delta to checkpoint
`d6aeb9a3`, using the fixture additions and new test linked above:

| Physical protocol | Peak tilt | Mean final 120-step tilt | Pedestal contact steps | Unchanged 0.15-radian peak criterion |
|---|---:|---:|---:|---|
| Prepare inward ballast before attaching load | 0.00774 rad | 0.000109 rad | 720 / 720 | Pass |
| Prepare outward ballast before attaching load | 3.14122 rad | 3.14012 rad | 93 / 720 | Fail; matched destabilizing control |
| Load attached before inward ballast moves | 0.21448 rad | 0.000108 rad | 720 / 720 | Fail; retained cold-loaded negative case |

This establishes a physical consequence of movable ballast in one prescribed
support geometry. It is an **EXPERIMENTAL** stability manoeuvre with an explicit
preparation requirement, not qualification of arbitrary mobile cranes or
deformable-ground support. No chassis pose, gravity or mass changes during the
operation. A separate free, zero-gravity impulse witness measured zero total
linear-momentum residual and a 0.00001174 model-unit angular-momentum residual
across the reciprocal actuator/Kick action.

Two loaded sustained-operation cases exercise telescope and elevation for
30,000 actual fixed 1/60-second steps each: 500 simulated seconds per component.
They reverse direction every 240 steps and repeatedly invoke bounded Pump and
Kick where supported. Each carries a two-unit independent payload on a fixed
reaction frame. Every 120 manual steps the harness yields a process frame to
flush frame-owned resources; the semantic timestep and count remain unchanged.
The rolling timing history stays at 3,600 entries, and only six checkpoint
records are retained. Both case bodies, constraints and private spaces retire
after operation. Godot's allocation monitor is recorded as a narrow diagnostic;
it does not establish process RSS or total native-memory bounds. Continuously
driven soak bodies do not sleep; the focused suite separately checks sleep and
commanded wake.

| Loaded sustained case | Registered bodies / joints | Maximum hook error | Maximum limit error | Step p95 / p99 |
|---|---:|---:|---:|---:|
| Telescope, 30,000 steps | 3 / 3 | 0.12585 cells | 0.04218 cells | 0.126 / 0.301 ms |
| Elevation, 30,000 steps | 3 / 2 | 0.13923 cells | 0.00284 rad | 0.099 / 0.170 ms |

Both actual payloads remained attached; all sampled poses/velocities remained
finite and commanded efforts stayed within their caps. Timing percentiles use
the final 3,600 samples. Godot reported allocation changes of 52,440 bytes for
the first soak and 5,168 for the second, including bounded observation and
checkpoint records. These narrow measurements do not justify a global memory
leak claim. The total suite wall time was 6.73 seconds on this hosted run.

Run the sustained suite with the selected native/Rapier libraries materialized:

```sh
godot --headless --path godot \
  --script res://tests/machinery_lab/ballast_stability_soak.gd \
  -- --machinery-output=/absolute/evidence/ballast-stability-soak.json
```

`MACHINERY_BALLAST_STABILITY_SOAK_RESULT` is the complete terminal record.
It requires six result rows, including the explicit cold-loaded negative case;
the qualification runner also checks both 30,000-step counts, fixed deltas,
3,600-sample timing windows, terminal/output agreement and absence of script
errors. Hosted wall-time percentiles are apparatus evidence, not a hardware
performance promise or owner physical acceptance.
