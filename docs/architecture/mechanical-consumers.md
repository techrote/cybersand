---
title: Production mechanical consumer contracts
status: Current
document-kind: contract
scope: Draft/HOLD dynamic scene-backed rosters and actual native segmented intervals
canonical-for: [mechanical-consumer-contracts]
last-reviewed: 2026-12-03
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
capacity excess refuse. The maximum is the existing 256 bodies and 1,024 shapes.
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
