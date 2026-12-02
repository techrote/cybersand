# Guarded CCD completion experiment

This is an isolated successor on `research/rapier-completion-003-relative-ccd-experiment`.
It is **not selected or published as a production runtime**. The selected addon
0.35.2, Rapier2D 0.35.1, Godot 4.7, cooperative join and existing worker-pool
policy remain unchanged. The experiment consumes the existing CCD substep budget.

## Corrective mechanisms

The fixed-target refinement applies an exact constant-orientation convex cast
after the selected proxy cast. It never advances an already accepted stop.
An exact initial-contact clamp requires a strictly approaching normal; deep
initial overlaps without a selected hit retain the selected path. This preserves
the departing and tangential controls that defeated the predecessor overlap
extension. It does not inflate geometry or clamp velocity.

The moving-target correction uses a private swept-target BVH populated from
active bodies' colliders. Fixed terrain is not scanned and the persistent BVH
is not modified. A converged exact relative cast may split the existing step at
impact. The same cast contract controls presolve endpoint suppression and the
postsolve correction. An authenticated no-hit prevents a false stop against a
target's frozen endpoint. Unsupported or unsuccessful casts retain the selected
path. Public CCDSolver method signatures and serialized state are preserved.

The moving-pair domain is deliberately bounded: awake, constant-velocity,
constant-orientation convex colliders; a dynamic CCD bullet and a nonbullet
dynamic or velocity-based kinematic target; initially separated; enough time on
both sides of the minimum CCD interval. External forces, effective gravity,
linear damping, angular motion or torque, constrained translation, enabled joints,
multibody membership, custom contact filtering/modification, position-based
kinematics, other bullets and single composite shapes retain selected behavior.
Several separately attached convex colliders are processed individually. They
are different from one Rapier compound shape, which this refinement does not
admit. General vehicle, rotational or accelerated CCD closure is not claimed.

## Local evidence before hosted qualification

Raw source-controlled differential development preserved all failed variants.
The selected core passes 205/385 required moving/near/slow both-bullet controls;
the combined candidate passes 385/385. All 149 excluded-domain trajectories match
the selected implementation exactly. A stronger family of 135 mathematically
separated endpoint paths passes 111/135 on selected and the earlier relative
experiment, and 135/135 on the combined candidate.

The unchanged 758-row translated-convex corpus records 52 corrected failures and
zero previous-pass regressions. It continues to report its remaining failures.
All 198 required rotation/torque trajectories match selected. The 54 overlap
observations remain finite and satisfy their motion predicate, including the
30 specifically required departing/tangential motion controls. These results do
not convert the whole historical corpus into a pass.

The exact local Linux addon built from
`e0c653a60b524ea3c204693924951b90459e2f90` has SHA-256
`0997bfd90a7fc34c4ad1bfb4b2c369f71e600e20bbd5d9e9435122bf23b50804`.
Its build passed the unchanged join and core-boundary gates. An initial actual
421-lifetime smoke run passes all 363 required cases (selected: 205/363), with no
changed excluded-domain trajectories. Formal committed-apparatus repeats and
hosted Windows qualification are separate requirements.

## Apparatus corrections retained explicitly

The first 419-lifetime development fixture incorrectly treated one-sided Godot
mask changes as exclusion: this addon uses OR matching. The corrected control
sets both layers or both masks to zero. Its original observations remain failures
of that attempted control, not evidence of a backend regression.

Three attached circle colliders make the original offset100 case a real grazing
impact. At an explicit witness time the upper child's center is within
`sqrt(4² + 2²)` of the rectangle, less than its radius5. That case is retained as
a required positive, and offset120 is added as the true near miss.

The accelerated bystander has constant force1000, mass2 and no collisions. Its
velocity and kinetic energy are independently analytical. Its position is bounded
between continuous ballistic motion and whole-step semi-implicit integration.
The earlier tighter lower bound omitted the solver's internal integration
partitions; that invalid assumption and the original failing observations are
retained. Equal bystander position across differing CCD partitions is not required.

The public late one-way mutation path changes addon metadata without refreshing
collider contact hooks. The CCD hook-exclusion specimen authors the one-way flag
before reattachment so it exercises an actual modified-contact collider. This
does not claim the separate late-mutation defect has been corrected.

## Hosted qualification and cost interpretation

`rapier-completion-ccd-experiment.yml` builds selected and experimental backends
from the same source on Linux and Windows. It runs the source-bound actual-addon
differential, unchanged 162-observation boundary gate, all four raw-core families,
and 21-profile fresh-process ABBA costs. Artifacts retain both runtimes, compiler
and engine identities, fixture sources, every raw result, logs and timing samples.
No LFS runtime is promoted by this workflow.

`ccd_completion.py` binds the Windows console launcher and actual GUI executable
separately, checks every build artifact, and preserves baseline failures alongside
candidate outcomes. Its repeated environment values are request labels: the
selected addon chooses its Rapier pool automatically; they are not asserted to
control the effective pool. Native worker scaling remains an application campaign.

`ccd_completion_cost.py` reports p50/p95/p99/worst step costs, total and median
process throughput and each ABBA cycle ratio. The .95 ratio is an additional
engineering target, not a rewritten historical threshold. Missed targets remain
visible even when the measurement apparatus completed successfully. Pulse-contact
profiles may change physical trajectories after the correction; ordinary control
profiles must retain sampled traces. No result is graphical FPS or native World
throughput. The earlier mixed, noisy local pilot is not performance clearance.
