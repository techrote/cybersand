# Neutral ground machinery specimens

These fixtures stress the mechanical demands behind the PixelTanks brief. They
do not implement a tank, its controller, tracks, native terramechanics, excavation,
or a production Rapier owner. They use the common laboratory's isolated World2D,
actual server state and finite 1/60-second steps. Gravity is 156 cells/s².

## Source grounding

The inspected source baseline is
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`.

| Existing source | Workload characteristic extracted |
|---|---|
| `godot/scripts/player_actor_catalog.gd`, `_build_vehicle` | A seven-part buggy/bike with real circle wheels, 0.28-mass suspension carriers, 0.48-mass wheels, 1.6–2.0-mass chassis, sprung guides and a jointed rider. |
| `godot/scripts/physical_actor_rig.gd`, `_create_joint` | Actual pins, two spaced groove guides for compliant slide alignment, damped springs, explicit joint anchors and collision suppression between connected parts. |
| `godot/scripts/physical_actor_catalog.gd`, Ripper entry | A sprung multi-body crawler; separate moving chassis/bogies rather than a decorative track drawing. |
| `godot/tests/test_physical_actor_rigs.gd` | Real-body joint/contact tests; existing outer bounds of 4 cells pin error, 0.6 cells slide overtravel and 0.25 radians rotary play, plus nonzero physical articulation. |
| `godot/tests/test_physical_actor_actuation.gd` | Release preserves actual momentum; direct server state is the witness rather than requested controls. |
| `godot/tests/test_rapier_manual_step.gd` | Manual physics steps, actual state readback and thin hard-terrain CCD assertions. |
| `docs/systems/physical-actor-rigs.md` | The current production rig budget is 1–8 parts, circles have conservative rectangular native masks, and target-machine feel is separate from fixture results. |

The laboratory deliberately extends this scale through repeated complete rigs
and extreme mass ratios. Its 20-mass turret chassis and ratios through 10,000:1
are hostile research inputs, not recommended production settings. The six-wheel
track approximation creates separate wheel contacts; it is neither a continuous
traction surface nor a fully articulated track simulation. Native cells and the
circle-to-rectangle occupancy approximation are outside these isolated fixtures.

## Specimen catalogue

`bodies` is the requested **dynamic** body budget. The fixture builds whole rigs
and fills the remainder with explicitly counted loose bodies. Static floors,
slopes and ridges are additional objects. The receipt records the actual object,
shape and joint populations. Fewer bodies than the minimum below is a refused
coverage request; it must not be scored as a passing reduced vehicle.

| Case | Bodies per unit | Steps / minimum | Physical witness |
|---|---:|---:|---|
| `machinery_wheels` | 3 | 360 / 240 | Actual wheel rotation, at least 2 cells of chassis travel, ground contacts, pin error and floor containment. |
| `machinery_suspension` | 5 | 480 / 360 | A roughly 44-cell drop, two spring-supported carriers, four measured groove guides, actual compression and hard contact. |
| `machinery_tracked_approximation` | 7 | 480 / 360 | Six roadwheels, separate contact on at least two, bounded axle error, drive and three 1.5-cell hard ridges. |
| `machinery_turret_mass_ratio_10` | 2 | 360 / 240 | An off-centre turret pin, reversible torque and a translational impulse; at least 0.1 radians relative articulation. |
| `machinery_turret_mass_ratio_100` | 2 | 360 / 240 | Identical geometry and oracle at 100:1. |
| `machinery_turret_mass_ratio_1000` | 2 | 360 / 240 | Identical geometry and oracle at 1,000:1. |
| `machinery_turret_mass_ratio_10000` | 2 | 360 / 240 | Identical geometry and oracle at 10,000:1; minimum authored part mass is 0.002. |
| `machinery_slope` | 2 | 240 / 180 | A real circular wheel moves at least 1 cell downhill on a 15-degree slope beside an independent frictional payload. |
| `machinery_projectile_impulse` | 2 | 240 / 180 | A 0.25-mass, radius-1 projectile at 180 cells/s hits a 4-mass target. Contact and target response must precede the later known impulse. |
| `machinery_breakup` | 3 | 360 / 240 | Actual joint retirement at tick 120 preserves instantaneous momentum; subsequent opposing wheel impulses produce at least 4 cells additional separation. |
| `machinery_debris` | 8 | 600 / 480 | A driven three-part cart meets five loose circular/rectangular pieces, with seeded small pose variations. |

The per-unit chassis and wheel checks apply to every complete rig. A single
working vehicle cannot hide a population of disconnected or stationary bodies.
The drive-span check uses observed extrema, not a final displacement which could
hide a valid return trip. This is a bounded actuation/contact witness; it does not
claim usable steering, traction quality or successful gameplay traversal.

## Fixed envelopes

These bounds are declared in `machinery.gd` before runtime execution. A failed
specimen is retained with its source and receipt; the limits are not expanded to
make that specimen green.

| Quantity | PASS envelope | DEGRADED envelope | FAIL envelope |
|---|---:|---:|---:|
| Maximum pin-anchor separation | ≤0.6 cells | >0.6 and ≤4 cells | >4 cells or nonfinite |
| Maximum groove cross-axis error or endstop excess | ≤0.15 cells | >0.15 and ≤0.6 cells | >0.6 cells or nonfinite |
| Wheel penetration below the flat floor | ≤0.6 cells | >0.6 and ≤2 cells | >2 cells or nonfinite |
| Known central-impulse response error | ≤0.0001 cells/s | None | >0.0001 cells/s |
| Projectile total linear momentum error before the scripted impulse | ≤0.01 mass·cells/s | None | >0.01 mass·cells/s |
| Contact, articulation, drive, compression and breakup witnesses | All declared witnesses observed | None | Any witness absent |

The outer pin and slide bounds retain the current real-rig regression's existing
geometric limits. The tighter PASS bands distinguish small error from a run
which merely stays inside that existing outer envelope. The floor and impulse
bounds are prospective apparatus contracts, not claims about measured behaviour.

Suspension compression requires at least 0.2 cells observed travel on **every**
guide. The rail oracle transforms both endpoints and the carrier anchor from the
actual body poses, then measures perpendicular error and projection beyond the
segment. It does not infer correct suspension from the existence of a joint RID.

The known impulse is applied at tick 120 with no intervening integration between
the before/after velocity reads. Its expected delta is `impulse / actual_mass`;
collision impulses, damping and gravity cannot obscure that local identity.
Projectile contact and target motion must already have occurred before this
tick, preventing the scripted impulse from manufacturing a projectile success.

The independent projectile momentum witness was added after the first negative
contact-observation result, with a prospective 0.01 mass·cells/s bound before its
diagnostic execution. It strengthens the apparatus and distinguishes a physical
collision from an absent contact report. It does not replace or loosen the
original contact requirement. Each pair records its first actual velocity
transfer, first reported contact, both contact sums and maximum pre-impulse
momentum error. The pair starts at total momentum (45, 0), with zero gravity and
damping. The later known impulse is outside this conservation interval.

`physical_envelope` and its reasons report geometric classification. Performance
and process-deadline classification belong to the common runner. These are
separate questions: a fast run with separated joints remains a physical failure.

## Deliberately hostile paired controls

| Control | Intervention | Required detection code |
|---|---|---|
| `machinery_wheels_no_ground` | Omit the floor; keep the original ground/contact checks. | `machinery_contact_missing` |
| `machinery_turret_unjointed` | Omit the actual turret pin; keep both local anchors and their geometric oracle. | `machinery_pin_anchor_separation` |
| `machinery_impulse_suppressed` | Skip the known impulse; retain the unchanged velocity response oracle. | `machinery_impulse_response` |
| `machinery_breakup_retained_joint` | Retain the live joints across the declared breakup boundary. | `machinery_breakup_separation` |

A control's failure is useful only if its named detection code appears. A parse
error, timeout, missing backend or unrelated assertion does not demonstrate that
the intended oracle works. Additional failures remain visible; nothing rewrites
the physical result to PASS. The controls change the workload in the laboratory,
not production code or the actual candidate architecture.

The common runner's stricter control verdict also requires that no unregistered
additional failure codes appear. Detecting the intended fault is therefore
distinct from a clean paired-control qualification. The original negative
controls are retained unchanged when the strict verdict is `CONTROL_INVALID`.

## Execution and interpretation

Use the common runner to bind source, engine, backend and machine identity. A
direct diagnostic invocation is:

```sh
"$GODOT" --headless --path godot \
  --script res://qualification/rapier_adversarial/run.gd -- \
  --case=machinery_suspension --bodies=32 --seed=1701 \
  --receipt=/absolute/new-output/machinery-suspension.json
```

Contact sums are reported contact points accumulated over steps; they are not
unique physical pairs or exact solver manifold counts. The common apparatus
caps reporting at 64 contacts per body, so high-contact observations are bounded
readback. Raw per-step traces, extrema and first failure details remain the
evidence. The intentionally synchronous observation work is measured separately
from the backend step; whole-loop throughput must not be called pure solver cost.

Graphical playback is supplied by the common specimen viewer. These geometric
fixtures do not certify PixelTanks visuals, owner Windows performance, a native
material terrain, or acceptance of any scheduling/persistence architecture.

## First development observations — 1 December 2026

The first 32-dynamic-body campaign completed all fifteen cases without a timeout
using the retained Linux Rapier v0.35.2 cooperative-BVH runtime and exact Godot
4.7.0. Its eleven positive specimens produced nine PASS envelopes, one DEGRADED
envelope and one FAIL. No limits were changed in response.

| Observation | Retained result and interpretation |
|---|---|
| Flat wheels | PASS; maximum pin error 0.1112 cells and minimum per-cart horizontal span 12.6929 cells. |
| Suspension drop | DEGRADED; maximum axle-pin error 1.0438 cells and maximum groove error 0.3186 cells. Both remain inside the outer 4/0.6-cell failure bounds but exceed the registered tighter PASS bands. |
| Six-roadwheel approximation | PASS; maximum pin error 0.0548 cells and minimum per-unit span 8.0354 cells. This does not measure production track quality. |
| Turret ratios 10:1 through 10,000:1 | PASS for the registered geometry, forcing and duration; maximum recorded pin error was below 0.0005 cells. This is not a general high-mass-ratio guarantee. |
| Projectile pair population | FAIL on reported contact witnesses for 15 of 16 targets, despite all targets receiving physical momentum. This is an **observation-contract failure**, not evidence of geometric tunnelling. |
| Slope, breakup and rubble | PASS for their declared bounded witnesses. Breakup preserves immediate momentum and releases real joints; the rubble cart's minimum span was 4.4688 cells. |

The code used for that first campaign has SHA-256
`a0bfbce3f03345e98774dd6d23bca98c56cc7abe5184127f1f4c401abad3e2b4`;
its shared context has SHA-256
`aacc4397b1726c915f5f0158d2d4aabc6808f452c788c8816c409a4140ac4ff8`.
Before/after file hashes agree for every individual invocation. The source-bound
invocations, raw receipts and original failures are retained in the development
evidence campaign; final integrated qualification is a separate run.

### Translation-dependent contact observation

The independent diagnostic found the following on the exact retained runtime:

| Identical projectile/target placement | Physical response | Reported target contacts |
|---|---|---:|
| One pair, target initially x=64 | Momentum transfer at tick 12; total momentum conserved | 40 accumulated contact-point samples |
| One pair, target initially x=224 | Momentum transfer at tick 12; total momentum conserved | 0 |
| Two pairs, targets initially x=64 and x=224 | Both respond physically | 40 / 0 |
| Two pairs, targets initially x=0 and x=160 | Both respond physically | 0 / 0 |

At x=224 the first physical response reads target velocity 10.5882358551 cells/s
and projectile velocity 10.5882339478 cells/s, with total momentum exactly 45 in
the captured float-valued readback. The simple inelastic reference is
`45 / (4 + 0.25) = 10.5882352941` cells/s. Across the 2/4/10/32-body diagnostic
cases, the maximum recorded pre-impulse momentum error was
`7.62939453125e-6` mass·cells/s, below the new 0.01 bound. All physical-response
witnesses passed while the original multi-pair contact witnesses remained failed.

`machinery_contact_probe.gd` repeats the reduced pairs and compares the common
state wrapper with an immediate independent
`PhysicsDirectBodyState2D.get_contact_count()` call. They agreed at every read;
the wrapper did not discard the observed contacts. Disabling CCD did not change
the recorded absence. Registering force-integration callbacks produced zero
callback invocations in this manual-step diagnostic, so those callbacks supplied
no independent contact evidence. These observations do not identify a backend
root cause or establish callback behaviour under ordinary automatic stepping.

To repeat one reduction:

```sh
"$GODOT" --headless --path godot \
  --script res://qualification/rapier_adversarial/machinery_contact_probe.gd -- \
  --bodies=2 --origin=224 --ccd=true --callbacks=true \
  --receipt=/absolute/new-output/contact-probe.json
```

The application-facing implication is a requirement for the architecture owner:
an absent sampled contact count cannot, by itself, be accepted as proof that a
body experienced no collision. This laboratory preserves the failure and its
independent momentum evidence without selecting an observer or integration fix.

### Control interpretation

The first 32-body campaign detected every declared fault code, but only the
unjointed-turret and retained-breakup-joint controls were clean under the strict
control rule. The no-ground control also failed traction and floor containment;
the suppressed-impulse control inherited the positive projectile fixture's
contact-observation failure. Those two 32-body results remain `CONTROL_INVALID`;
no additional allowed codes were introduced after observing them.

The reduced two-body positive projectile fixture passed. Its separately run
two-body suppressed-impulse control failed only `machinery_impulse_response`,
with the expected 2 cells/s missing velocity change. That matched pair provides
clean sensitivity evidence for the impulse oracle while retaining the invalid
32-body control and the unresolved contact-observation result.

The diagnostic machinery source SHA-256 is
`b8b7e7c705c37a184c17b85489f8615d9600871f46a54911b219f68895e09042`.
Both campaigns used Godot executable SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`
and Rapier library SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
These are cloud development observations. Shared-host timing is not an owner
Windows performance claim, and no production architecture is accepted here.
