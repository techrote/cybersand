---
title: Foundation mechanics — isolated Godot addon comparison
status: Current
document-kind: research
scope: Draft/HOLD experimental evidence; no selected runtime or production setting change
last-reviewed: 2026-11-30
---

# Foundation mechanics

The completed foundation campaign contains **144 successful measurement
processes: 16 cases, three runtime/worker arms, three repetitions**. Fourteen
cases have equal recorded mechanical observables across the arms. The two
fixed-wall CCD cases have different motion traces between versions. Contact
reporting changes even when the recorded motion agrees. These results support
specific statements about the small fixtures; they do not establish general
backend compatibility, performance qualification, or owner-machine approval.

The separate [static compound removal finding](query-anchor-removal.md) remains
a concrete migration blocker: a removed shape still participates in physical
collision in the official modern addon. The ordinary mechanics controls do not
cancel that finding.

## Apparatus, identities, and what equality covers

The [registered inputs](../../../../tools/rapier_renaissance/experiments/plans/foundation.json)
run through a headless Godot SceneTree script that creates an inactive
PhysicsServer2D space and advances it explicitly. It loads no CyberSand scene,
cellular simulation, native worker, player controller, or fluid algorithm. The
space has zero linear and angular damping. Godot coordinates in this dossier
are pixels; mass and impulse are in the corresponding engine working units.

| Arm | Actual artifact | Worker request |
|---|---|---|
| Accepted baseline | Selected CyberSand addon 0.35.2 / Rapier 0.35.1 with its existing cooperative BVH join backport | Automatic, as selected; this artifact has no modern thread-count override |
| Modern one worker request | Official addon 0.36.1 Linux editor release payload | `GODOT_RAPIER_NUM_THREADS=1`; initial procfs name capture did not independently identify effective workers |
| Modern automatic | The same official modern payload | Override removed from the child environment |

Every process used Godot `4.7.stable.official.5b4e0cb0f`, executable SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`. The baseline
library is `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`;
the modern editor library is
`9ac402459932a4c69ecccdbba5e65c7691ddb36edd42acc5a2f130aed65c8d75`. All runs
used the same hosted Linux x86_64 machine, reporting AMD EPYC 7763 and nine
logical processors. This is not the owner's Windows 11 / Ryzen 5600X / TITAN RTX
environment.

The campaign alternated the arm order on odd repetitions. Each process had a
180-second watchdog; none timed out or emitted a captured runtime error. The
complete [campaign manifest](../../../audits/2026-11-30-rapier-renaissance-001/experiments/foundation-initial/campaign.json)
retains each receipt hash, input, artifact identity, source identity and attempt.
The [reduced results](../../../audits/2026-11-30-rapier-renaissance-001/experiments/foundation-summary.json)
were produced by the [receipt-only reducer](../../../../tools/rapier_renaissance/experiments/reduce_foundation.py).

Equality is deliberately scoped. Freefall, rest/stack, spring, and motor cases
retain a digest of every recorded body-state sample. The initial friction and
restitution digests also include contact reports, and their full traces were
not retained; the cross-version mechanical comparison for those cases covers
the recorded final states and summary observables. Contact-cache comparisons
cover their sparse body-state samples. The reducer preserves these distinctions
instead of interpreting a changed instrumented digest as changed dynamics.

Within each arm, the three repetitions have identical recorded mechanical and
instrumented observables. This is repeatability of these finite workloads on
one host, not a promise of cross-platform or arbitrary-scene determinism.

## Freefall, mass, inertia, rest, and stack

| Control | Recorded result in all three arms | Interpretation |
|---|---|---|
| Freefall, gravity 980, one second | y=492.041321; downward velocity=979.998169 | Equal finite-step response |
| Rectangle 20×10, mass 1, impulse `(10,0)` at `(0,5)` | inverse mass=1; inverse inertia≈0.024; immediate vx=10; angular velocity≈−1.2 | Agrees with the rectangle inertia and impulse equations |
| Same rectangle, mass 4 | inverse mass=0.25; inverse inertia≈0.006; immediate vx=2.5; angular velocity≈−0.3 | Correct mass scaling in this shape |
| One resting rectangle, sleep enabled | All asleep by step 44; tail speed=0; base penetration≈0.008568 pixels | Same sleep and resting position |
| Same rectangle, sleep disabled | Tail maximum speed worst≈6.85×10⁻⁷ pixels/s; base y range=0 | Numerical velocity noise at a stationary position |
| Sixteen-body stack, sleep disabled | Tail maximum speed median≈0.1140, p95≈0.2014, p99≈0.2061, worst≈0.2063 pixels/s; base penetration≈0.137871 pixels | Equal recorded stack behavior; the upper bodies are not perfectly still |

Rest and stack measurements use 1,200 steps at 1/60 second and retain the final
600-step window. A fixed base position does not prove that the entire stack is
motionless; the maximum-body-speed statistic explicitly catches the remaining
motion.

The freefall position differs from the continuous expression
`g*T*T/2 = 490`. Four semi-implicit substeps per 1/60-second step give the
discrete expectation `490 + g*T*(dt/4)/2 = 492.041667`, close to the recorded
f32 value. This interpretation is consistent with the captured default of four
solver iterations/substeps. It is not evidence of an additional force or a
modern-only regression. The exact case receipts preserve both the continuous
reference and the observed state.

For the mass control, `I=m*(width²+height²)/12`, `Δvx=Jx/m`, and
`Δω=−offset_y*Jx/I` provide independent references. The fixture checks immediate
impulse response before stepping as well as the following state. It does not
yet qualify asymmetric compound centers of mass, runtime mass recalculation,
or changing inertia during a body split.

## Friction, restitution, springs, and motors

With both friction coefficients zero, a body started at 100 pixels/s travels
599.999329 pixels in six seconds and retains that horizontal velocity. With
both coefficients 0.5, it stops by the fixture's `|vx|<0.01` threshold at step
17 and travels 9.983632 pixels. Those final mechanical observables agree across
all arms. The recorded friction-magnitude sum changes between versions and
must not be used as the signed loss of momentum; its semantics are discussed
below.

The restitution-zero control has no upward rebound. At configured restitution
0.8, the ratio of the first recorded upward velocity to the previous step's
downward velocity is 0.790196 in every arm. These samples straddle a finite
physics step: incoming speed is 416.499451 and outgoing speed 329.116180
pixels/s. The measured ratio is not an instantaneous material coefficient.
The first subsequent apex is y=38.701702. A finer-dt convergence experiment is
still needed before assigning a material-parameter error to the solver.

The damped spring starts at separation 60 with rest length 40, stiffness 20 and
damping 1; it runs 720 steps at 1/120 second. Every state-sample digest agrees
across arms. A second case changes rest length to 20 and stiffness to 40 at
step 360; its complete state digest also agrees. The final positions are
40.158443 and 24.608179 respectively, with nonzero velocities. These are
transient-response observations, not assertions that the spring has settled
or that its stiffness has been calibrated against a continuum model.

The pin motor changes target angular velocity from +2 to −2 rad/s at step 180
of 360. All arms produce the same recorded trace and final angular velocity
approximately −1.999912 rad/s. The test covers runtime direction reversal in
this unloaded, single-joint fixture. Joint limit interaction, mass-ratio stress,
chains, and motor work accounting remain separate tests.

## Contact impulse reporting and freshness

For a freshly solved, awake mass-1 body resting under gravity 980 at `dt=1/60`,
the expected net contact impulse is `m*g*dt=16.333333` in engine working units.
This reference does not assign a fresh impulse to a sleeping body. The accepted
baseline reports approximately 20.416668 after warm starting, while the modern
addon reports approximately 16.333334. The body-state samples are equal.

This matches the upstream core change
[37eeac7, “fix total impulse reporting”](https://github.com/dimforge/rapier/commit/37eeac7dec6addd6a94a237b4874ca0b676d70da).
Its changed accumulators remove the previous step's warm-start contribution
from the reported total, and bank each completed substep before scaling the
next warm start. The added upstream test independently uses resting `m*g*dt`.
For this four-substep configuration, the old report's extra substep explains
the factor 1.25. It is a reporting correction, not evidence of a 25% change
in the actual support force.

| Phase in the completed cache fixture | Baseline report magnitude | Modern report magnitude | Body state |
|---|---:|---:|---|
| Settled, dt=1/60 | 20.416668 | 16.333334 | Asleep |
| Still asleep, dt changed to 1/120 | 20.416668 | 16.333334 | No new motion |
| Woken, first step at 1/120 | 12.250001 | 8.166667 | Awake |
| Woken, subsequent steps at 1/120 | 10.208334 | 8.166667 | Awake |
| Forced asleep, gravity set to zero | 10.208334 | 8.166667 | No new motion; cached value retained |

The aggregate getter reads the retained narrow-phase contacts. Dividing the
cached modern 16.333334 by a newly selected 1/120-second delta would produce an
apparent force 1960, although the body did not undergo a new solver update.
Changing gravity to zero while the body stays asleep likewise leaves a nonzero
reported impulse. `get_contact_count()` is not a reliable freshness substitute:
the fixture records zero during ordinary sleep but retains two reported
contacts after explicitly setting the sleeping flag in the later phase.

The integration consequence is that force, damage, friction, or hydro adapters
must define which solver step a contact sample represents and whether that
body participated. A last-known support load may be useful, but it must retain
its original sampling time instead of being treated as fresh impulse every
render or simulation tick.

There is another separate semantic distinction in the exact modern
[query accumulator](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/query.rs):
the normal getter sums signed manifold-normal vectors, while the friction
getter sums magnitudes of individual tangent impulses. Opposing tangent
impulses therefore cannot cancel in the friction scalar. It is neither a net
friction vector nor friction work; work needs direction and contact-point
relative motion. In a stack, the base body's net normal vector can balance
only its own gravity even though its floor contact carries the stack, because
the upper-body contacts push in the opposite direction.

## CCD: automatic fixed-geometry behavior and a real response difference

The initial CCD controls fire a radius-1 ball at 6,000 pixels/s toward a
one-pixel-thick fixed wall centered at x=50. The step is 1/60 second, so the
unconstrained displacement would be 100 pixels. Neither the per-body
CCD-disabled nor the cast-shape setting tunnels through this wall in either
version.

This is expected from the exact core
[0.35.1](https://github.com/dimforge/rapier/blob/3e12c2679cb1940a876bde93af9cec0cf2f57944/src/dynamics/rigid_body.rs)
and [0.36.1](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/rigid_body.rs)
APIs: fast dynamic bodies automatically sweep fixed colliders unless the
world's maximum CCD substeps is zero. The per-body flag upgrades the sweep to
kinematic and dynamic bodies; two bullet-enabled bodies do not sweep one
another. `is_ccd_active` reports that the speed threshold was crossed, not that
the per-body bullet flag is enabled.

The completed static-wall fixture therefore does **not** distinguish a fully
disabled CCD engine from an enabled one. It does reveal a reproducible version
difference: after the first step, the baseline records x=49 and vx=6000, while
the modern addon records x=49.579655 and vx=0. The baseline loses the velocity
on the following step. Both then resolve the remaining overlap. The three
repetitions within each arm agree. These are different response traces even
though the simple final “did it cross the rear face?” criterion is false for
both.

Informative follow-up controls are a kinematic target, a dynamic non-bullet
target, the two-bullet case, and fixed geometry with world CCD substeps set to
zero. Moving the fixed wall to an unaligned position alone would not isolate
the per-body flag. These follow-ups were not executed in the completed initial
campaign.

## Timing evidence and limits

`step_us` times the explicit extension `space_step` call. It excludes the
subsequent explicit query flush and the GDScript state reads. It is not a full
CyberSand frame time or a rendering measurement. Every individual trial retains
median, p95, p99, worst and sample count using linear interpolation at
`(n-1)*q`; the reducer does not average percentile values into a fictional
pooled distribution.

| Scene | Baseline auto | Modern 1 worker | Modern auto |
|---|---:|---:|---:|
| Freefall | 47 µs | 22 µs | 58 µs |
| Rest, sleep enabled | 37 µs | 19 µs | 31 µs |
| Rest, sleep disabled | 42 µs | 24 µs | 57 µs |
| Sixteen-body awake stack | 50 µs | 62 µs | 61 µs |
| Spring | 35 µs | 29 µs | 41 µs |

These are medians of the three trial medians. The process order is controlled,
but unrelated research compilation could run on the shared host. The fixtures
are also too small to establish solver scaling. The values suggest useful
workloads for a later quiet-window measurement; they do not select a thread
count or establish a speedup on the owner machine.

The first apparatus attempted to read Linux thread names from zero-length
procfs files using `get_file_as_string`, resulting in empty names. The recorded
task counts remain observations, but the empty name is an instrumentation
limitation and must not be interpreted as the count of Rapier workers.

## Evidence preservation and outstanding scope

The execution environment restarted after the campaign. Workspace-backed
receipts survived; temporary toolchains, source mirrors, and built binaries
did not. The [checkpoint manifest](../../../audits/2026-11-30-rapier-renaissance-001/experiments/checkpoint-after-restart.json)
records the copied evidence. The
[frozen source manifest](../../../audits/2026-11-30-rapier-renaissance-001/experiments/source-snapshots/manifest.json)
preserves the exact initial fixture and runner bytes, verified against every
campaign receipt, plus the initial core apparatus sources. Later runner
improvements do not rewrite those original identities.

Remaining work includes scale and timestep convergence, asymmetric compound
mass/inertia and body splitting, meaningful CCD controls, high mass-ratio and
loaded joint behavior, immediate query refresh versus stepping, and sparse
compound mutation cost. The authored fixtures for some of these are apparatus,
not measured results. A narrow static-compound lifetime patch is source-only
until separately built and run. No result in this dossier changes a production
binary, selected backend, runtime default, or owner acceptance state.
