---
title: Structural research extension protocol
status: Current
document-kind: reference
scope: Draft/HOLD preregistered constraint, contact, repeated-erosion, area-admission and accepted-terrain investigations
canonical-for: [rr002-structural-extended-protocol]
last-reviewed: 2026-11-30
related-documents: [README.md, physics-protocol.md, native-protocol.md, geometry-alternatives.md]
---

# Extended structural protocol

This record defines the next causal controls before their formal runtime block.
The initial instruments and retained results remain available. A new source
capsule is created before each experiment, and every result—including failed
staging, refusal and negative mechanical controls—receives a fresh output name.

## Pinned geometry mutation

**Question:** does the detached rebuild alternative preserve an existing
mechanical constraint, as well as pose, mass and final space membership?

The source bridge's body is suspended from a real static anchor body in the same
space. The joint is created only after both bodies belong to that space, and
the initial type must read back as PIN. An empty second-body RID is explicitly
excluded: the computational investigator established that it does not install
a working pin in the accepted addon. The fixed world anchor and its local body
coordinate are recorded. Actual endpoint error is measured every sampled step;
the nominal joint type is not accepted as evidence of an intact backend link.

Original full replacement, exact delta, detached replacement and unchanged
publication use the same corner edit and mass/COM shift. Compare endpoint error,
body trajectory, angular response and the first post-edit steps, then installation
cost. No arbitrary owner quality threshold is assigned in advance. The ideal
constraint has a fixed endpoint; observed error relative to the unchanged and
original controls determines whether further numerical qualification is useful.

After the first retained control showed actual constraint loss despite a nominal
PIN, a separately identified causal arm, `detached_full_replace_repin`, was
registered. It repeats the same detached geometry transaction and explicitly
recreates the known fixture pin at its original world anchor before stepping.
The rebind calls are timed separately and included in the transition cost. This
tests whether restoring the backend link restores the constrained trajectory;
it is not a generic joint-graph restoration strategy. Authored local anchors,
motors, collision exceptions, callbacks, generations and transaction ownership
would require separate reconstruction contracts.

## Repeated erosion under load

**Question:** does exact rectangle matching remain correct after repeated server
order changes, and does its single-edit advantage survive sustained contact?

A canonical perforated plate loses 8–32 top-edge cells one at a time. Each
publication has an independently verified exact union, mass and inertia; all
intermediate covers remain within 512 rectangles. At the 512 case this selected
sequence retains 512 rectangles throughout, so it avoids a falling-shape-count
explanation. Edits are separated by at least eight actual steps. Optional load
adds two simple bodies through the same source bridge, staying within its
three-body private-space limit. Their states are retained around edits and at
completion. A tail of additional steps examines persistent support and motion.

Per-edit installation plus the next eight steps is reported. Edits inside one
process are correlated observations, not independent repetitions. Three new
processes per selected arm provide the replication boundary. All original and
experimental arms receive the same accepted publications. The unchanged arm
is an observation/no-mutation control and is never treated as equivalent work.

The first 32-edit run exposed a reproducible apparent support gap in the delta
arm, near the cumulative COM shift. A follow-up adds actual backend ray queries
through two unchanged outer boundaries after the final step. This distinguishes
body/local-shape readback agreement from actual world collision placement, and
can separate a geometry-offset hypothesis from a contact-cache hypothesis.
The separately registered `exact_diff_refresh_transforms` arm reissues every
unchanged local shape transform after the source's mass/COM update. The extra
calls are timed and included in the transition; an unchanged result remains
useful negative evidence about that proposed refresh mechanism.

An independent computational source review identified a narrower countercontrol:
Rapier v0.35.1 can recycle contacts after local mass-property changes, whereas a
FILTER_CONTACT_PAIRS hook excludes the pair from that recycling path. The
`exact_diff_filter_hook` arm adds one collision exception to a distant shapeless
static sentinel, so none of the tested floor or load contacts is excluded. All
arms in this apparatus revision create the same sentinel. The hook is enabled
before settling. This is a source-derived diagnostic use of the accepted runtime;
it is not a production exception policy or a rebuilt backend. Actual source and
query controls must accompany any interpretation.

A separate `cargo_shift` family holds the canonical512 structural cover fixed
while32 unit-mass, noncolliding Sand cells move from top holes to bottom holes.
The collision union is unchanged and total mass remains constant; exact COM and
inertia are recomputed from structural plus Cargo unit cells. This specifically
tests the unmodified public bridge's existing mass-only update path, rather than
inferring that an experimental delta failure is limited to that experiment.
No live World transport or material transfer is simulated by the physics runner;
the native publication's admission/moment contract is a separate control.

The later `cargo_frame` reduction holds **mass, inertia and all four collision
rectangles constant**, leaving the COM frame as the changed mass property. A
32×16 one-cell-thick rectangular frame contains 92 structural cells. Two
noncolliding Sand Cargo cells move from `(15,1),(16,1)` to
`(15,14),(16,14)`. The exact total mass is 94, inertia is
16336.868794326241, and COM y changes from 7.861702127659575 to
8.138297872340425, a difference of 0.2765957446808507 cells. The native Registry
must independently admit and reproduce both active local states. No live
transport is asserted.

The preregistered comparison uses the original mass-only bridge, unchanged
publication, the filter-hook diagnostic and unchanged-transform refresh, with
both Cargo directions and three fresh processes per condition. It retains the
same floor, all-arm sentinel ownership, actual boundary rays, mass/COM/inertia
readbacks and surviving shape handles. Six hundred settling steps precede the
publication; six hundred later steps check persistent support and sleep. The
source-derived prediction is a support error with the sign of the COM-y change
in the original arm, removed by contact-refresh controls. A smaller, absent or
inconsistent effect is retained and would narrow the 512-shape interpretation.
This is a reduced application counterexample, not a new upstream repair effort.

## Sliding representation quality

**Question:** does an equivalent collision cover change macroscopic friction or
angular disturbance when no geometry mutation is required?

After settling, the body receives a common 40-cell/s horizontal COM velocity and
explicit activation. The unchanged-publication control retains each selected
exact cover. Record COM travel, velocity history, angular motion, penetration,
reported contact features and kinetic energy. A continuous Coulomb approximation
may help interpret results once the actual material-combination convention is
established; it is not an assumed numerical acceptance threshold. Additional
mutation arms can be compared only after the unchanged-cover control is understood.

## Area capacity with spare body slots

**Question:** can local storage area, independently of body or shape count,
defer mechanical fragmentation within the current M4 limits?

The frozen Registry is configured with sixteen owners, 16,384 cells per local
box, 65,536 total local cells and 512 shapes per body. Four 128×128 sparse parents
contain 256 material cells and 64 islands each. Repeated fragment preparation
is expected to identify whether the four allocated boxes exhaust area while
twelve owner slots remain. Refusals must retain payloads, clocks, ownership,
geometry revision and active phase. An explicitly authored deletion and retirement
of one whole sparse parent then releases area; the identical split is attempted
again. Deleted material is accounted for explicitly. This executes Registry
storage and transfer, with synthetic physics receipts, not World or Rapier.

## Accepted-main terrain publication

**Question:** how does the already incremental accepted-main terrain path behave
when one chunk itself is geometrically complex, and what does its time budget
actually bound?

The exact accepted-main `rapier_physics_bridge.gd` and coupling helper are frozen
separately. The minimal stage supplies a clearly identified constants-only
`CyberCellWorld` stand-in for otherwise-unexecuted material predicates; no native
or reference cellular World runs. A real scene-tree body satisfies the ordinary
bridge initialization contract, outside the tested terrain. Static chunk shapes
and manual stepping use the accepted Rapier binary.

One 64×64 chunk contains a bounded checkerboard subset. The planned sequence is
initial installation, identical snapshot, one-cell erase, restore, complete
replacement with the opposite parity and clear. It records queue time, actual
budget-call time, retained handles, first-eight-step time, exact shape readback
and point-query occupancy. Query/readback observations follow those eight steps
so they cannot silently consume the deferred work before the timing window.
The initial budget is the accepted Workbench caller's 4,000 µs value. Source
already checks the deadline only after a whole chunk operation; an overrun would
characterize an existing cooperative contract, not establish a faulty clock.

The fixture does not time native rectangle preparation, rendering, whole Main
scheduling or contacts with moving bodies. It specifically tests per-chunk
complexity; it must not be described as rebuilding all terrain on one global
static body. The accepted chunk implementation already reuses exact rectangles.
