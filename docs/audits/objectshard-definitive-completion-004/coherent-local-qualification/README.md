# Coherent mechanics: implementation and local qualification

**Disposition: Experimental / Draft / HOLD.** This is the independently checked
local engineering result for source `978bb44064708966e04e2111031e333a791c5871`,
tree `f57c97461364d730d6523ed9ed8a7e55fd37e056`. It uses the pinned Godot 4.7 and
Rapier 0.35.2 binaries with a source-matched native extension built using GCC 14.2
under the explicit local compiler-drift diagnostic option. It is not a pinned
CI or production admission receipt. Later integrated candidates require their
own source-matched execution.

## Actual corrections

The compact readback previously fed the backend's principal rotation directly
into a continuous native motion contract. Crossing the ±π branch therefore
appeared as an almost full-turn segment. The destination now retains continuous
rotation against the authenticated prior native observation. Native resource
readback compares periodic orientation only where the backend necessarily
returns a principal angle. Translation, actual incremental rotation and all
motion-envelope limits retain their existing checks. This corrects the late
refusals of cases 0010, 0085 and 0157 without enlarging a physical bound.

Full and compact reservations now share one coherent resource lifecycle. Both
reserve bounded bodies and exact canonical shapes while detached from the
solver space. Native source debit and authenticated terrain installation occur
before either representation creates its live colliders. Activation installs
the exact reserved geometry while frozen and then enables the rigid body.
Recut children follow the same contract. A reservation that another caller has
already attached is refused with material and clock custody. Actual frozen
retirement still requires a detached static resource with no collision layers.

This lifecycle change is required by observed backend mechanics. In case 0382,
the earlier lifecycle produced different collider handle ordering despite
identical geometry and mass. The selected Rapier backend then cached a
different speculative rectangle contact manifold: the first differing cached
manifold was step 1638; the first differing solver impulse and body motion were
step 1665, interval 105. Delaying only the full body's installation corrected
0382 but regressed 0381. Delaying only the compact produced the opposite
tradeoff. Both partial changes were rejected. The common detached installation
contract makes both cases exact, including their ordered contact observations.
No dummy resource allocation, solver substitution or numerical tolerance was
used.

Production compact admission and recutting use the same exact canonical
row-run rectangle cover as the full representation. If that cover exceeds the
existing compact rectangle capacity, the native source remains a full body.
The historical alternate decomposition remains available only in its versioned
geometry controls. An unexecuted over-capacity compact receives no equivalence
credit. The atom, rectangle, slot and global capacities are unchanged.

Implementation commits on the specialist branch are `c1c5b66cb`, `307120b70`,
`82c72c241`, `77340222d` and `978bb4406`. Integration uses selected equivalent
cherry-picks; this receipt authenticates the exact source and tree above.

## Complete local denominators

The immutable original register contains 135 RedBrick cases. The additional 45
executions are separately identified segment-count controls: cases 0010, 0085,
0157, 0307, 0336, 0339, 0340, 0381 and 0382, each at 1/2/4/8/16 segments. A derived
fixture has its own versioned identity and hash. It never receives original 405
population credit.

| Observation | Original 135 | Versioned 45 |
| --- | ---: | ---: |
| Full trajectories completed |108|45|
| Underdetermined original full obstruction preparations |27|0|
| Compact admissions |100|30|
| Completed full/compact pairs |75|30|
| Pairs exact at all 120 exported intervals |75|30|
| Original compact obstruction preparations |25|0|
| Capacity refusals, with full-source custody |8|15|
| Other compact eligibility refusals, with full-source custody |27|0|
| Coherent physical refusals in executed trajectories |0|0|
| Unexplained executed full/compact divergences |0|0|

The 75 original pairs include every historically strict passing RedBrick pair.
The isolated coherent comparison does not qualify case 0291's separate mixed
native-motion frontier. Its compact eligibility refusal also receives no
compact trajectory credit. Mixed contact is qualified by its own actual-engine
experiments.

Across 36 segment-instrumented executions, all 28,800 paired solver segments are
exact in pose, velocity, mass, inertia, effective inverses, COM, sleep, CCD,
consumed time and native acceptance. Their ordered contact observations are
also exact: 11,026 segments contain contacts, totaling 42,231 contact entries per
representation. Only terrain resource identifiers are normalized, using the
authenticated common terrain chunk identity; manifold values and ordering are
unchanged. Fifty refused compact executions preserve their exact source
inventory, installed physical state, tick and solver-step frontier.

| Principal original case | Corrected result |
| --- | --- |
| 0010 |120/120 intervals and120/120 original segments exact|
| 0085 |120/120 intervals and1,920/1,920 original segments exact|
| 0157 |120/120 intervals and480/480 original segments exact|
| 0307 |120/120 intervals and120/120 original segments exact|
| 0336, 0339, 0340 |Canonical compact capacity refusals; full trajectories complete|
| 0381 |120/120 intervals and1,920/1,920 original segments exact|
| 0382 |120/120 intervals and1,920/1,920 original segments exact|

The historical complete three-representation exact-original result remains
0/405. These results concern admitted coherent representations and explicit
capacity/eligibility fallback. They do not assert that independent native
debris reproduces coherent angular motion.

## Independent checks and retained evidence

Specialist C independently authenticated all 180 fixture identities and raw/gzip
log hashes, then reduced all 310 initial installed physical states: 135 original
full, 100 original compact, 45 control full and 30 control compact. All 310 pass
the exact analytical unit-square cover, correctly rounded binary32 mass and
inertia, exact backend inverse properties, configured and effective COM, and
original world-COM error contract. No invalid state was admitted by that
independent reduction.

Additional actual-engine checks on this native runtime passed: 623 compact
resource/physics assertions, 1,430 same-space assertions, and 66,849 canonical
production follow-up assertions. The latter retains 65,535 historical geometry
mask controls as geometry-only evidence and separately executes five compact
capacity refusals and two full fallback trajectories. It adds no original 405
credit.

`register.json` contains every case identity, outcome, raw-log hash, compressed
log hash and byte count. `qualification.json` contains the exact aggregate and
all refusal-custody results. `segment-contacts.json` records every paired
contact comparison. `independent-mass-readback.json.gz` is the complete
independent readback; `runtime-build-inputs.json` authenticates all compiled
native inputs. `manifest.json` hashes these portable receipts.

The complete raw engine records remain losslessly compressed under the paths
recorded in the register: 38,043,210 compressed bytes represent 1,124,871,316 raw
bytes. They must be retained as the campaign artifact when transferring this
receipt. Historical pre-correction, rejected partial-lifecycle and backend
contact-autopsy logs remain separate; this directory does not rewrite them.

Subsequent contact-response and support-erasure fixtures are independent work
on later sources. Their outcomes must not be attributed to this frozen local
candidate. Performance acceptance, pinned Linux/Windows execution, complete
405-case representation-specific admission, mixed contact and final cumulative
handoff remain the integrated candidate's qualification responsibilities.
