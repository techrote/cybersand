---
title: ObjectShard M4 physical resilience and focused evaluator
status: Current
document-kind: runbook
scope: M4-RESILIENCE-001 corrections to issue 803, bounded physical continuation and source-bound focused Windows delivery; Draft/HOLD without merge authority during this mission
canonical-for: [objectshard-m4-resilience-001, objectshard-m4-bounded-motion-recovery, objectshard-m4-focused-evaluator]
last-reviewed: 2026-11-30
related-documents: [objectshard-mainline-convergence.md, objectshard-workbench-playtest.md, ../research/objectshard-m4-workbench.md, ../audits/objectshard-m4-resilience-001/M4-RESILIENCE-001-HANDOVER.md]
---

# ObjectShard M4 physical resilience and focused evaluator

**M4-RESILIENCE-001 remains Draft/HOLD in [PR #797](https://github.com/techrote/cybersand/pull/797).**
The owner physically tested the sequence-17 evaluator and reported two terminal
motion holds in [issue #803](https://github.com/techrote/cybersand/issues/803).
This corrective mission supersedes the earlier acceptance-closure expectation
that only physical acceptance remained. No merge or Ready transition is
authorized during this mission. Structures remains disabled by default.

The [definitive handover](../audits/objectshard-m4-resilience-001/M4-RESILIENCE-001-HANDOVER.md)
separates original observations, executable reconstructions, implementation,
local development evidence, hosted qualification and actual owner acceptance.
The original sequence-17 application, runtime and archive remain unchanged.
Neither a reconstructed scene nor a hosted pass is an exact replay of the two
owner snapshots or acceptance on the owner's behalf.

## Demonstrated failure modes

Small fragments exposed a stale Fire contact validator: it retained a fixed
0.20-radian limit, storage-bounds reference and origin interpolation, while
ordinary motion and Water used the occupied-material centre-of-mass contract.
Even a remote ordinary Fire cell activated that inconsistent path. Fire now
uses the same bounded motion domain and conservative sampling as the existing
contact contract. No translation, corner-travel, body or sample limit increases.
The owner snapshot did not identify its exact rejecting predicate; the
Fire-on/Fire-off native and real Rapier witnesses establish the corrected
failure mode without claiming a deterministic replay of the lava incident.

Dense Water can fail for two separate reasons. Repeated ring searches may
exhaust the global probe budget despite usable cells just vacated by the
structure. The attached planner now checks a preallocated list of those cells
first, charging both its scan and candidate checks to the same budget, with at
most 64 candidate checks per source. Every destination still obeys the existing
64-cell radius, final structural mask, immutable actor occupancy, ingress fence,
empty-material and reservation predicates. The original ring search remains
the bounded fallback. There is no unrestricted search or inventory deletion.

Other dense arrangements genuinely have no destination. A fractional pose can
cover more grid cells than the previous pose even for a three-by-three body.
Searching farther cannot create free material capacity. This case requires an
explicit physical constraint under the ownership protocol below.

## Bounded continuation of an executed physical interval

The native owner records the exact rejecting stage, predicate, body identity,
geometry revision, previous and attempted poses, motion bounds, search counts,
commit flags, material revision and semantic tick. A refusal is recoverable only
when it is `no_destination_within_radius` or `relocation_probe_budget` during
displacement planning, before composition or material mutation, with contact
state and poses restored and the current occupancy receipt unchanged.
Storage-capacity anomalies, stale composition, invalid geometry, inconsistent
ownership and every other unproved failure remain fail-closed.

Main then applies a real, perfectly inelastic material-exclusion constraint to
the responsible dynamic body, normally at its previously accepted native pose.
If another structural body blocks that return, a bounded connected group may
be constrained together only after the simultaneous path is proved safe.
Selected bodies' actual linear and angular velocities become zero and they
remain awake and dynamic; unrelated bodies keep their actual post-step state.
This is a local dissipative contact approximation, not an assertion that the
unconstrained trajectory was preserved. Subsequent ordinary physical intervals
can move the body when destinations become available.

Before mutation, a bounded conservative sweep checks the full correction path
against the current Main-owned actor and hard-surface roster and the structural
owner's bodies and terrain. The pinned Rapier broadphase can miss objects
inserted or moved after its last step; the guard therefore reads current RID
geometry/transforms and uses direct pairwise shape queries. It does not advance
Rapier to refresh a query. Unsupported geometry, collisions or exhausted guard
budgets explicitly refuse correction. Rotation is covered by midpoint-oriented
rectangles enlarged by the conservative arc bound. Exact tangency can be
excluded by strict swept-AABB interior separation; no penetration tolerance is
introduced.

The group policy, `previous_native_pose_group`, exists because a moving fragment
can occupy another fragment's previously accepted position. Returning just one
body then creates a real collision even when the two previous poses and the two
actual poses are clear. Discovery starts with the refused body and the specific
blocking structural RID, adding only further blocking structural owners within
the existing sixteen-body bound. Every target must match an actually observed
previous RID pose and unchanged installed geometry. Main certifies simultaneous
relative paths between members, and keeps the ordinary strict sweep against
every foreign collider. The current and prior RID matrices, exact rectangle
shapes and COM references are read directly; scalar-double fixed-axis separation
uses a second-derivative enclosure and a subtracted arithmetic error allowance.
At most sixteen subdivisions and 65,536 tested pairs are permitted. Unproved
paths refuse before any physical write. All selected RIDs are written without
yielding or advancing physics, then their exact target transforms and stopped,
awake state must read back before the native continuation is submitted.

The completed solver step can leave a small actual penetration between two
members. Such a pair may depart only when all current SAT axes prove a positive
initial overlap, its minimum-depth direction is unambiguous, the previous target
is strictly clear on that same axis/order, and every ordered corner-pair support
difference has a nonnegative derivative over the whole return. The derivative
bound subtracts curvature and arithmetic allowances. This proves a non-deepening
departure from the actual contact; it introduces no penetration tolerance.
Initially clear and newly encountered pairs retain the strict clear-path proof.
Pure axis-aligned translation can also prove exact tangency with error-free
endpoint sums and unchanged separation order. Rotation, inexact endpoint sums,
inward departure, uncertain axes and still-overlapping targets cannot borrow
that exact-arithmetic route.

A previous floor contact can be retained only with an actual earlier physical
observation, unchanged body geometry and a floor installed before that earlier
observation. A bounded path certificate must prove that its maximum depth never
exceeds that previously observed contact depth. Continuous coverage and every
other collider remain guarded. This handles solver contact jitter without
lifting a fragment into a neighbor or expanding its native footprint into
trapped Water. It does not grant a general penetration tolerance or authorize
an authored initial overlap to masquerade as a completed physical observation.

There is one narrowly proved floor exception. A previous accepted pose can
already contain Rapier's ordinary floor penetration, or a new solver step can
rotate a previously clear resting body slightly into the floor. Blindly
returning to the old pose need not prove a safe correction. For an unchanged, coplanar structural terrain floor
installed before the completed physical step, the guard may choose a minimally
raised grid-aligned pose within the existing four-cell translation limit.
The full conservative correction must move every material point upward,
preserve continuous floor coverage, end without floor penetration and pass
the ordinary sweep against every other collider. A new floor, a foreign
collider, a changed terrain receipt, a ceiling or an unproved sweep refuses.
This is an explicit `static_terrain_monotone_upward` constraint, not a general
penetration allowance or an extension of the motion envelope.
The actual post-step pose can also be just clear while the previous native
pose penetrates the same floor. Initial penetration is not a prerequisite:
the unchanged inequality, upward COM travel at least motion radius times
absolute angular travel, proves every material point moves monotonically
away from that plane. A clear point cannot enter it. Bodies wholly below the
top plane remain ineligible, and every unrelated collider still requires the
ordinary strict sweep. Diagnostics distinguish the initially clear case.
Grid clearance must also satisfy the conservative radial rotation bound;
the repeated resting-contact witness needs one extra upward cell, then remains
bounded through 96 consecutive physical intervals. The combined native/Water
witness independently verifies that the selected target preserves ownership.

Main reads the actual corrected RIDs into a fresh common pose serial. The
worker's `constrain_motion` command must match the rejected control serial,
original motion lease, owner generation, geometry and complete pose roster.
Only the responsible body, or the explicitly named connected group, may change.
For a group, sorted distinct IDs must include the responsible body, and the
worker's own native snapshot and the native coordinator independently bind
every target to its previous accepted pose. Cumulative native-authored member
IDs must match Main and worker records, with no member processed twice.
An already applied
ordinary actor sample cannot be submitted again. Native accepts the new
structural sample without repeating GCR preparation, actor effects, Rapier or
elapsed time. The original interval advances only after a genuine native
applied-pose acknowledgement and matching pose echo.

The rejected physical excursion still happened. Before rolling public contact
state back, native retains its provisional Fire/Water exposures, ingress fences
and actual poses in a private, preallocated journal. Pending history fences
ordinary motion, semantic ticks and edits. The dedicated native
`constrain_motion` entry point revalidates the World revision, composition,
tick, body identities and fresh full pose roster, restores that history and
samples the actual corrective sweep. If another distinct body requires a
constraint, the combined history is restaged under the same bounded journal.
Only a successful composition commits it; contact capacity, changed authority
or an unproved continuation remains explicitly held. Actual excursion contact
is neither discarded nor replayed as another elapsed physical interval.

At most 16 distinct structural bodies may each be constrained once per already
executed segment. The existing physical substep limit is unchanged. A second
refusal for the same body, a failed guard, a changed actor state or an unproved
native continuation holds explicitly. Recent recovery evidence is bounded to
32 events and records both successful acknowledgement and failed continuation.
Normal publication remains with PUBPRES; a recovery diagnostic grants no
material, physical or clock authority.

Explicit paused inventory inspection can also request a bounded census of all
resident native chunks. This reads stored cells independently of the material
ledger, includes off-canvas material and refuses before scanning if its cell
budget is insufficient. It does not run continuously or substitute a clipped
viewport count for the World inventory. That distinction matters for Smoke
from repeated thermal fragmentation, which can leave the visible canvas.

## Focused qualification and evaluator delivery

The request `.github/objectshard-resilience-run.json` activates only
`.github/workflows/objectshard-m4-resilience.yml` on the integration branch.
The original mainline request and all full Ready/non-Draft admission jobs remain
unchanged. The previous mission's temporary integration-branch push opt-ins in
`native.yml` and `gdextension.yml` are removed: otherwise every corrective push
would launch the complete campaign despite Draft status. Main pushes, manual
full runs and the complete Ready/non-Draft PR requirements are preserved.
The focused campaign runs selected native ASan/UBSan suites, source-matched
Linux and Windows native runtimes, actual Rapier/Workbench cases and independent
execution from the delivered Windows archive. Its evidence must be described
as focused qualification, never full integrated CI or production runtime
publication. A local GCC 14 development build does not substitute for the
pinned hosted build.

The request explicitly selects either a fresh build or retained native input
reuse. The retained route pins the original application/tree, run/attempt, two
successful runtime jobs, platform artifact IDs, names and provider ZIP digests.
It verifies the original eight-file archives and uses the unchanged custody
reader to compare all 135 native/build inputs with the successor application.
Original binaries and receipts remain byte-exact, and the resulting record
identifies the application and original build separately. This is useful for a
delivery-tooling repair after successful physical execution. The successor
still runs its own complete focused physical inventory and independent Windows
extraction; earlier gameplay receipts are never relabeled at the newer source.

The new complete portable evaluator authenticates the original sequence-17
archive and payload before reusing its portable dependencies. It replaces the
application and native runtime with the exact candidate and original build
receipts, retains historical evidence as history, and has its own explicitly
focused manifest. It does not patch or overwrite the owner's previous evaluator
or saves. The archive includes ordinary Structures-off launch, intact
Multi-storey tower, the original eroded Owner Tower, dedicated lava and dense
Water starts, mixed materials, editing, diagnostic collection and integrity
verification. A small update archive reuses every byte-identical original file
and constructs that same complete evaluator in a fresh sibling folder. It reads
only the hash-pinned original inner ZIP, verifies its original manifest, checks
every resulting file, invokes the unchanged complete evaluator verifier and
installs the sibling only after success. The original evaluator, ZIP and saves
are never written. Complete source history is retained through authenticated
original Git objects plus a standard successor bundle; the new clean Git
configuration, ancestry, connectivity and tracked source validators remain
mandatory. This avoids retransferring the unchanged compiler, engine, assets and
Git history. A complete fallback archive is independently read back by the
producer and every member hash is compared with the same full target manifest.

The independent Windows runner authenticates the provider-delivered update and
the exact target manifest, executes the actual shipped **Apply Update.cmd**, and
then repeats the existing integrity, launch, loaded-module, physical and
diagnostic-collection checks from the resulting complete folder. Its paths
contain spaces, parentheses and Unicode. Earlier base qualification transfers
no new application credit, and a successful byte-copy unit test grants no
Windows execution credit.

The bundled five-minute guide explains the distinction between **Restore start**
(the current authored arrangement, including edits) and reselecting a named
demonstration (its original recipe). The Owner Tower fixture intentionally
retains historical erosion; the Multi-storey tower is the intact baseline.
Neither route restores live fragment poses, velocities or pending transactions.

The full final campaign remains deferred until both lanes and combined focused
regressions pass, the corrected evaluator receives actual owner physical
retesting, and the candidate stabilizes. Then the applicable exact-head
admission, runtime publication, Ready and merge contract can be considered in a
subsequent authorized phase. This mission performs no merge.
