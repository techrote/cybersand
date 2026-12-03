# Bounded segmented-owner experiment

**3 December 2026 — separate research donor; full consumer admission HOLD.**
The final Linux mechanical specimen passed **6,483 assertions**, with natural
exit 0 and no captured engine diagnostics. It exercised actual Rapier solver
segments, point and central wrenches, independent contact controls, query-flush
reentry and retirement. It performed **zero native operations**. Its native
acknowledgements are explicitly synthetic host attestations. This result does not
admit ObjectShard, native fragment custody, any vehicle, or the extension into the
production evaluator.

The [cumulative register](segment-experiment-register.json) binds all seven retained
attempts and the corrected prototype code commit
`f6a33c13eb2b68c22fd3a24d10f40b52248ab7c6`. The application base is
`ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`; both loaded runtime artifacts were built
for that base. The prototype and test are identified fixture overlays, not a
claim that the Windows package executed these files. A later
[frozen-core replay](segment-experiment-007.json) at donor
`589e5f602a03370edfa56797c774057a92ab401f`, based on final application
`feeb9b9c8a170a2f83434c1f677ba8980280b8ed`, also passed all **6,483 checks** with
natural exit 0 and no captured diagnostics. That replay authenticated 1,198
staged application source files against the exact donor commit and exercised the
frozen production observation optimization. The prototype and fixture bytes were
unchanged. The mechanical specialist independently reviewed force/COM semantics,
once-only dispatch, consumed duration, reentry and capture guards; that read-only
review found no semantic blocker within the bounded mechanical scope.

## One owner and one solver invocation

The selectable prototype is
[`segmented_owned_session.gd`](../../../godot/qualification/consumer_contracts/segmented_owned_session.gd),
with its [actual-engine fixture](../../../godot/qualification/consumer_contracts/test_segmented_owned_session.gd).
It derives from the existing production owner and retains its exclusive space
lease, logical roster, generation, command validation, retirement and query-flush
authority. Each admitted segment invokes the inherited `super.advance()` exactly
once. There is no second physics owner or independent scheduler. The production
owner scripts and ordinary single-step route are unchanged by this donor.

An interval freezes the current semantic duration and a uniform partition of
1–16 segments. The final segment consumes the exact remaining duration. It admits
only the current owner generation and step, a next interval sequence, and an
explicit host native generation/tick/lease. Once an instance selects this route,
legacy `advance()` cannot bypass its interval gates. A normal production owner,
or an experimental instance that has not selected the route, retains its ordinary
single-step behavior.

The ledger distinguishes four events:

1. An actual solver segment completes and publishes detached mechanical values.
2. A matching host segment attestation acknowledges that particular observation.
3. The host attests native motion completion with an actor sample identity.
4. A later matching native tick attestation closes the interval.

Only the last event publishes the distinct completed-interval view. Intermediate
mechanical observations identify the actual segment and explicitly do not claim
a completed native tick. Capture refuses every active or quarantined interval.
Even at the completed boundary, ordinary capture remains
`physics_session_only`; this prototype cannot manufacture native custody.

Wrong identities before dispatch consume no solver time. Changed or refused
post-step attestations quarantine the interval, preserving physical time already
consumed. A real native cancellation/recovery protocol is absent, so the prototype
does not attempt to make an admitted but rejected native permit reusable.

## Force duration correction and preserved failed experiments

The first two attempts exposed a concrete selected-backend behavior. In addon
0.35.2, the convenience force methods convert force into impulse using
`RapierSpace::get_last_step()`. That value is the reciprocal of the project
physics tick setting, not the delta passed to the explicit manual space step.
See the pinned upstream
[force implementations](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs)
and [space timing implementation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs).

Reissuing those convenience forces once per shorter segment therefore delivered
too much total linear and angular impulse. Both unsuccessful variants retain
their exact failure dispositions:

| Attempt | Checks | Failed assertions | Disposition |
| --- | ---: | ---: | --- |
| [001](segment-experiment-001.json) | 872 | 80 | Inherited short solver delta plus unscaled convenience forces; excessive segmented wrench response. |
| [002](segment-experiment-002.json) | 932 | 80 | Explicit short backend step plus the same force calls; the same excess persisted. |
| [003](segment-experiment-003.json) | 5,460 | 0 | Duration-integrated impulses through the existing owner; initial free and contact populations passed. |
| [004](segment-experiment-004.json) | 6,481 | 3 | Retirement fixture did not establish its actual-server contact pose, so its callback assertions were invalid. |
| [005](segment-experiment-005.json) | 6,481 | 0 | Corrected actual-server pose; real retirement callback executed. Later review added a missing consumed-time assertion. |
| [006](segment-experiment-006.json) | 6,483 | 0 | Final source: retained actual consumed duration after callback retirement, with both new assertions passing. |
| [007](segment-experiment-007.json) | 6,483 | 0 | Exact same prototype replayed above frozen production core `feeb9b9c`, including its owner observation optimization. |

The initial suspicion that inherited GDScript dispatch ignored the overridden
delta was wrong. A velocity-only differential on the original first variant
measured four actual displacements of 0.25 at velocity 60 over four 1/240-second
segments. This remained true after changing the global tick setting. The second
attempt and independent clock disproved that hypothesis; it is not retained as a
backend finding.

The corrected donor uses the inherited solver path. During segmented dispatch,
only the continuous commands are integrated to impulses for the actual segment:
central force and torque multiply by segment duration; `force_at` retains its
separate world-axis offset from the body origin and uses the qualified
`impulse_at` delivery. Authored COM is consequently applied by the existing
backend exactly once. This also preserves individual distributed force points.
Impulse, velocity and sleep/wake commands dispatch only on the first segment;
they are not replayed. The global project tick setting is never modified by the
prototype itself.

## Actual mechanical evidence

The corrected [execution receipt](segment-experiment-006.json) and subsequent
[frozen-core replay](segment-experiment-007.json) record the command,
source commit/tree, file hashes, runtime receipt hash, terminal measurements and
diagnostic scan. The engine was pinned Godot
`4.7.stable.official.5b4e0cb0f`; runtime identities are in the cumulative register.

Free-flight central and point wrenches ran with partitions **1, 3, 4, 7, 15 and
16**. Each segment checked independently predicted linear and angular response
using mass 2, inertia 20 and nonzero authored COM `(1, 2)`. Queue admission and
interval admission caused no movement. Per-segment time summed to exactly one
admitted 1/60-second interval within the specified floating-point tolerance.
A following empty interval confirmed that neither the original impulse nor
expired forces replayed. The test changed the global project tick setting after
the first segment to verify the frozen-duration contract; the candidate response
continued to follow the admitted segment duration.

For the central-force case, the expected final angular velocity was 0.365. The
measured 16-segment result was 0.3650003374. With an additional application-point
force, the independent 16-segment prediction was 0.4107603715 and the actual
result was 0.4107607305. The point-force prediction samples the actual rotation
before each segment. Different segment partitions need not produce identical
trajectories when COM rotates during force application.

Contact controls compared the experimental owner to a separate unowned Rapier
space receiving explicitly calculated impulses and the same solver partition.
Both spaces used matched contact policy and actual initial server transforms:

| Segments per interval | Intervals | Candidate / reference actual steps | Candidate / reference contact steps | Worst pose / linear / angular difference |
| ---: | ---: | --- | --- | --- |
| 1 | 60 | 60 / 60 | 60 / 60 | 0 / 0 / 0 |
| 4 | 60 | 240 / 240 | 240 / 240 | 0 / 0 / 0 |
| 16 | 60 | 960 / 960 | 960 / 960 | 0 / 0 / 0 |

These controls establish the same result for the same partition and inputs in
this specimen. They do not establish equivalence between partitions, general
contact accuracy, a CCD correction, or performance parity.

Each contact population also delivered an actual query-flush callback. Attempts
from that callback to step another segment, use legacy advance or capture were
refused without an extra solver step. A separate actual contact callback requested
shutdown: one solver segment had already executed, the owner retired, and the
interval quarantined. Its ledger retained one completed segment and 1/240 second
of physical time, with zero acknowledged segments and zero completed intervals.

## Unsupported custody and consumer capabilities

The host attestation dictionaries are deliberately not a native receipt decoder.
No native material operation was called by this experiment. Current production
native APIs do not supply ObjectShard's motion-lease/acknowledgement protocol, and
echoing these identities cannot substitute for that protocol. Actual native
motion admission, acknowledgement, later native progression, cancellation and
partial-failure recovery must be integrated and qualified together.

Dynamic logical membership, per-member incarnations, coherent fragment cohorts,
cargo transfer, in-place geometry and mass mutation, new queries and actuator or
joint operations are not added. Existing supported whole-assembly replacement
must not be described as live roster mutation. The native World remains the
material authority. This donor neither accounts native materials nor establishes
reciprocal momentum or energy conservation.

The production programme also retains transverse CCD exclusions and incomplete
high-speed contact-impulse aggregation. A future structural damage or load
consumer must not treat those aggregate getters as complete impact loads. This
experiment did not change them or qualify that use.

No Windows, graphical, full-consumer, native coupling or performance result is
claimed for this optional donor. Production delivery remains independent of it.
The common extension stays **HOLD — NATIVE TRANSACTION AND CONSUMER ENGINEERING
REQUIRED**, while its measured mechanical ledger is available for independent
review and the next actual native integration specimen.

## Integration handover

Keep this donor independently selectable after the frozen production core. First
establish an authentic native motion receipt interface and a lease cancellation
or quarantine recovery contract. Then add generation-consistent coherent cohort
admission and per-member lifecycle identities under the same owner. Require real
native effects and material-accounting assertions before connecting ObjectShard
or cargo consumers. Query and actuator extensions should be limited to the
actually required tank, vessel and aircraft specimens.

The Linux mechanical replay on frozen core `feeb9b9c` is complete; rerun this
population after any later core change and on Windows before considering
extension admission. Preserve
the failed attempts and the unsupported limits above. Do not make the core
Windows evaluator or owner acceptance depend on this research branch.
