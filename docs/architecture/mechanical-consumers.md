---
title: Production mechanical consumer contracts
status: Current
document-kind: contract
scope: Draft/HOLD dynamic scene-backed rosters and actual native segmented intervals
canonical-for: [mechanical-consumer-contracts]
last-reviewed: 2026-12-12
related-documents: [rapier-owned-physics-sessions.md, rigid-body-and-cellular-coupling.md, ../operations/rapier-production-convergence.md]
---

# Production mechanical consumer contracts

RAPIER-MECHANICAL-CONSUMER-CONVERGENCE-005 extends the selected production
foundation on `integration/rapier-mechanical-consumer-convergence-005`.
It remains Draft/HOLD. The [source register](../audits/rapier-mechanical-consumer-convergence-005/source-register.json)
records live donor identities and distinguishes a successful workflow from a
qualified physical capability. Mainline adoption and physical Windows owner
acceptance remain separate requirements.

## Mechanical authority and roster admission

`CyberRapierOwnedSession.initialize_cohort` explicitly selects a dynamic
scene-backed population. The original `initialize_owned` and compatibility
routes retain their static, nonempty admission contract. An empty dynamic
population retains the same exclusive space lease; adding or retiring bodies
does not create another owner or secretly advance physics.

`reconcile_members(generation, roster_revision, members)` validates the complete
successor before physical detachment. Each main-thread member contains a logical
ID, a live same-space `RigidBody2D`, a positive sample extent, and a geometry
revision. Duplicate identities/RIDs, foreign spaces, malformed properties and
capacity excess refuse. The low-level owner uses the shared coupling ceiling of
4,096 bodies; dynamic reconciliation additionally limits the aggregate to 1,024
shapes. The semantic reconstruction/capture route separately limits its admitted
population to 256 bodies and 1,024 shapes. Those are different boundaries: the
larger low-level capacity does not admit a larger standard vehicle consumer.
The retained original roster campaign exercises populations through 256 bodies.
Removed members are detached from the solver space before roster publication;
their scene owner still retires the nodes. An unconfirmed detachment quarantines
the session. There is no claim that committed retirement can always roll back.

Shape data/transforms and authored mass, COM and inertia are read through the
selected backend. A changed configuration under an existing logical ID requires
a newer geometry revision. A detected stale revision blocks advancement until a
valid reconciliation. Godot supplies no disabled-slot getter: scene-backed shape
enablement remains under the exclusive consumer's authored-node contract;
out-of-band raw server mutation is unsupported.

Dynamic command envelopes add `roster_revision` to the existing generation,
sequence, target-step and command fields. Pending commands prevent roster
replacement, so retained slot indices cannot silently address a successor body.
Reusing an absent logical ID is permitted only at a newer roster frontier.
Detached observations contain that revision and copied geometry revisions.
Unchanged reconciliation is a no-op, avoiding unnecessary query/publication work.

Legacy positional cellular samples do not identify a dynamic roster and refuse
on this route. `pack_cohort_body_states` and `apply_cohort_cellular_results`
explicitly fence native sampling and result application with owner generation
and roster revision. These methods do not certify native material ownership by
themselves; the coupled interval below owns that additional boundary.

## Native segmented intervals

`mechanical_interval_session.gd` derives from the existing owner and retains
its sole space lease, one-step implementation, query flush and completed
observation publication. `bind_native_world` accepts only a real
`CyberNativeCellWorld` exposing the native interval operations. A dictionary
echo, callback acknowledgement or synthetic witness cannot bind this route.

The supported order is `begin_interval`, then repeated `prepare_segment` and
`advance_segment`, followed by `complete_interval`. Native preparation fences
the next segment; the same mechanical owner applies commands and advances it;
the consumer translates its completed observation; native commit validates and
installs the actual poses/sample; fresh native status confirms consumption.
Completion advances exactly one native semantic tick. Native semantic time,
mechanical segment time and graphical time remain distinct. The initial native
duration is 1/60 second, divided into 1–16 finite segments.

Forces queued before interval admission are per-time loads sustained across
the interval. Impulses, velocity assignments and sleep commands apply once.
The selected addon uses the global tick duration in convenience force calls,
so the interval owner explicitly integrates force/torque as an impulse over the
actual segment duration. Application-point offsets remain relative to body
origin; the backend applies authored COM. Per-segment commands submitted after
preparation apply only to that segment. Replaced or removed members cancel their
remaining sustained loads, with an explicit count; earlier delivered effects
are not undone.

The native lease, actual object instance, native generation, owner generation,
interval ID, segment order and duration all bind the receipt. The final segment
uses the remaining admitted duration to avoid accumulated-time drift. Native
and mechanical consumption are recorded separately. Once a solver step has
completed, a refused native continuation produces a partial HOLD and requires
retirement/replacement; cancellation never claims to rewind evolution.

Native material may also commit before the first solver segment. Interval
admission records actual World revisions and the authoritative coherent
inventory's identities, material revisions and geometry revisions. Native
authoring, ownership transfer, ignition or fragmentation makes subsequent
cancellation partial even when both consumed-time counters are zero. A Prepared
reservation has not acquired material and remains reversible. Cancellation
preserves the actual material and fences further use until explicit recovery.

## ObjectShard material ownership and changing populations

`object_shard_owned_session.gd` binds an actual native coherent-material roster
to the leased dynamic cohort. Empty ObjectShard populations keep their owner and
native World; admitting a new fragment changes the roster revision, without
creating a second solver owner. The scene-backed adapter currently bounds its
material cohort to 16 bodies; the registered continuity population is
0, 1, 2, 4, 6, 8 and 12 bodies. These bounds are distinct from the generic
semantic consumer's 256-body limit and its aggregate 1,024-shape limit.

| Native material stage | Authoritative inventory | Mechanical representation |
| --- | --- | --- |
| Terrain or grounded structure | Native World cells | Native terrain colliders |
| Prepared detachment | World remains unchanged; reservation is prospective | Frozen reserved body, not active |
| Committed inactive | Native coherent inventory after exact World debit | Verified geometry awaiting terrain and activation acknowledgements |
| Active body or fragment | Native coherent inventory | Sole owner advances the acknowledged body and returns completed poses |
| Geometry pending | Native coherent inventory with a new revision | Geometry, mass, COM and inertia require fresh readback/acknowledgement |
| Reabsorption prepared | Coherent inventory remains owned until native commit | Frozen and detached before World commitment |
| World committed / body retired | Material returned through the native contract | Old representation retires; fresh native terrain is installed |

Stale geometry revisions refuse before continued mechanical evolution. Existing
logical IDs and surviving body RIDs remain stable across supported geometry
mutation; the adapter updates the COM velocity consistently with the retained
point velocity. Structural separation admits real new fragments from native
inventory. Material and mechanical ownership are distinct ledgers, and neither
a collider nor a detached observation creates material authority.

The whole-world material census and completed-pose witnesses belong to the native
coordinator. A mechanical capture cannot reconstruct this inventory by itself.
Reabsorption after motion uses the supported native destination/occupancy
contract; it is not an arbitrary inverse of prior mechanical integration.

## Consumer command planning and time

The shared adapter reads completed physics and verifies the current authored
configuration. In a prepared interval, `capture_for_commands` permits this
planning read without granting semantic reconstruction. The previous observation
duration and next command duration are separate values. Interval identity, phase,
segment index, native generation and roster revision fence the plan until queueing.

For four segments, the owner advances four solver segments of 1/240 second, commits four
native pose/occupancy frontiers and then completes one native tick of 1/60 second.
An interval load is integrated over their sum; a queued impulse is delivered once.
Cancelling after two segments records 1/120 second of irreversible mechanical
progress and does not invent a completed native tick. A later graphical frame
does not supply an implicit missing segment.

## Qualification and compatibility

The original #885 research registry and its historical failed/unsupported
classifications remain intact. The new explicit cohort and interval routes need
their own actual-engine qualification. Native ObjectShard adoption, complete
vehicle application migration, cross-platform replay, runtime publication and
the final extracted evaluator remain separately recorded gates. A parsing or
small fixture pass does not certify those larger requirements.

Selected backend versions, ordinary Workbench compatibility, Structures default
OFF, renderer defaults, material identities, native World authority, save formats
and the 32,768 terrain/render rectangle bound are preserved.


## Cumulative ordinary Workbench custody transfer — 4 December 2026

The cumulative candidate adds an explicit `CyberSimulationWorker`
`workbench_mechanical_acquire` boundary. Admission requires an ordinary paused,
actor-free Workbench with completed authoring/capture requests and no active
persistent-area or controlled-experiment owner. An unstarted owner refuses;
admission does not silently choose or create a different threading mode.
The original worker exits and
joins before the same native World is lent to the main-thread mechanical owner.
If post-join admission refuses, the original worker resumes. If that thread
restart itself fails, a failed immutable host snapshot makes the existing
session-replacement recovery available; a stopped owner is not left displaying
healthy progress, and the native World is not falsely marked corrupt.
Native pool workers remain native-only. The returned lease binds the original
World instance, native generation and Workbench generation; no replacement World
or second simulation loop is created by enablement.

Once native Workbench admission installs its session packet, generic body and
equipment publications refuse. The original Main can still hold its predecessor
display until it consumes the native commit acknowledgement; those late packets
must not repopulate the retired generic mailbox. Existing Workbench actors keep
their session/epoch-fenced `set_workbench_sample` route. Mechanical admission
continues to reject any retained live actor or generic body state after joining.

`workbench_mechanical_pump` consumes the existing ordinary brush and Paint
mailboxes at an idle, completed or cleanly cancelled native interval frontier.
It applies the existing view/execution settings and advances no native tick.
The pump reports `changed` separately from `publication_required`: a pause
acknowledgement or completed no-op paint needs a current immutable snapshot,
without requiring a native geometry or roster rescan.
Attached native brushes pass through the coherent-material coordinator's
ordinary edit and quantity-accounting path. `workbench_mechanical_publish`
retains ordinary immutable rendering and acknowledges a single-step serial only
after one actual native semantic tick. Stale leases, the wrong thread, prepared
or partial intervals, competing legacy physics publications and a second worker
start refuse. Native ticks, solver segments and render publications remain
distinct counters.

Mechanical enablement is opt-in. The baseline worker path is unchanged when no
lease is active. Native-only persistent capture, flattening, agent construction,
material-profile replacement and generic scenario/reset commands explicitly
refuse during the lease; ordinary Paint stays available within its existing
paused-authoring contract. Native worker count remains that of the admitted
World and changes through a fresh setup. Retirement does not erase material or
resume a mechanically held World: the application retires the physical owner
and replaces the session before ordinary background ownership resumes.

`test_cumulative_mechanical_worker_lease.gd` executes the actual worker Thread,
its join, ordinary queued material editing, the selected native/Rapier owner,
1/4/16 segments, native pools of 1/4, single-step publication and stale/partial
refusal. Its `--all-segments` option exhausts every admitted count from 1 to 16
with both pools. This seam fixture is separate from the ordinary graphical application
witness and from hosted/physical-owner platform acceptance.

`test_cumulative_mechanical_native.cpp` exercises composed mechanical masks in
the actual cumulative native World. It covers cellular and Wave execution,
native pools of 1/2/4/6, moving occupancy across chunk and botanical support
boundaries, sparse resident edits, two literal epoch wraps, overlap refusal and
fresh-receipt recovery. Each native tick compares semantic and physical hashes
and work counts against a one-worker reference. Literal epoch and botanical
certificate verification modes remain active independent oracles. Mask-only
publication is checked to advance no native tick; actual selected-engine
segmentation remains the responsibility of the Godot fixture above.
