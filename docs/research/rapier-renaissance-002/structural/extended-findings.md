---
title: Constraint continuity, sustained erosion, terrain granularity and structural capacity
status: Current
document-kind: reference
scope: Draft/HOLD retained accepted-runtime and frozen-native structural experiments; no production qualification
canonical-for: [rr002-structural-extended-findings]
last-reviewed: 2026-11-30
related-documents: [README.md, extended-protocol.md, contact-refresh-findings.md, measured-findings.md, requirements-and-opportunities.md, owner-observation.md]
---

# Local geometry changes have consequences beyond installation time

The extended investigation rejects two apparently attractive shortcuts in their
unqualified form. Detaching and reattaching a body destroys an existing backend
pin even though its Godot joint type still reports PIN. Retaining unchanged
colliders while moving the centre of mass can preserve stale contact anchors,
creating a persistent gap or penetration. The latter also occurs in the
unmodified public ObjectShard bridge's mass-only Cargo path. These observations
make actual constraint motion and support geometry mandatory companions to
shape-count, RID and timing receipts. [Contact investigation](contact-refresh-findings.md).

Separate accepted-main terrain tests expose a publication-granularity limit:
the four-millisecond cooperative budget is checked after a complete chunk
operation. A complex 64×64 chunk can therefore consume far longer than that
budget. Native lifecycle tests independently show that local bounding-box area
can defer splitting while twelve of sixteen body slots remain free. These are
different limits with different remedies; upgrading solver throughput alone
does not remove either one.

## Evidence and replication

The [extended archive](evidence/extended-01/archive-inventory.json) retains source
capsules, run manifests, complete traces, raw failures, digests and owner-package
checks. The [independent structural reduction](evidence/extended-analysis.json.gz)
covers 118 actual physics processes and verifies archive checksums; the native
probes retain their separate material, storage and admission checks. Its
[reducer](../../../../tools/rapier_renaissance_002/structural/analyze_extended.py)
can regenerate the compact record. Each formal condition uses three fresh
processes. The 32 edits within one process are correlated observations, not
32 independent repetitions. The computational workstream additionally reviewed
81 contact/constraint runs using its own reconstruction code.
[Independent review](../computational/evidence/structural-contacts-independent-review.json).

Mechanical cases use Godot 4.7 and the accepted repaired Linux addon SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
ObjectShard source is the unmerged public M4 head
`eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`; terrain source is accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The experiment protocol identifies
every stand-in and omitted subsystem. Hosted Linux measurements do not describe
the owner's Windows/Ryzen machine. [Identities and scope](README.md),
[registered controls](extended-protocol.md).

## A surviving joint object does not establish a surviving constraint

The pinned fixture installs a real static anchor body and a real dynamic compound
in the same space before creating their pin. It checks the actual world position
of the material endpoint against the fixed anchor during 600 settling steps,
one corner edit and 240 subsequent steps. Empty second-body RIDs are excluded:
the computational investigator showed that the accepted addon leaves such a
pin uninstalled. [Pinned traces](evidence/extended-01/pinned-mutation-01.json).

| Geometry publication | Maximum observed anchor error | Nominal joint type after edit |
|---|---:|---|
| Unchanged control | 0 cells | PIN |
| Original full replacement | 0.0000153 cells | PIN |
| Exact rectangle delta | 0.0000153 cells | PIN |
| Detached replacement, one rectangle | 48.001823 cells | PIN |
| Detached replacement, 512 rectangles | 48.026730 cells | PIN |

These are three-process observations, not invented numerical acceptance bounds.
The detached body falls to the floor. The gap is large enough to reject this
method for the tested constrained body regardless of its installation time.

The wrapper's `set_space` destroys the original backend body and recreates a new
one. Removing that body also removes its attached engine joints. The surviving
Godot joint object can still answer PIN without representing a live backend
constraint. A separately registered `detached_full_replace_repin` arm explicitly
recreates this fixture's known pin before stepping; all eighteen rebind/control
trials preserve the endpoint within 0.0000153 cells. The rebind calls are timed
and retained. [Reconstruction control](evidence/extended-01/pinned-reconstruction-01.json),
[exact-wrapper review](../computational/wrapper-mutation-source-review.md).

This is evidence for a missing lifecycle operation, not a generic joint-graph
restoration solution. Motor settings, limits, softness, connected-body identity,
authored local anchors, callbacks, collision policy and error recovery would
all require explicit preservation. Recreating the fixture's default pin does
not qualify those mechanisms or prove a bitwise identical trajectory.

## Terrain is already incremental, but one chunk remains indivisible

The terrain instrument uses the exact accepted-main bridge and coupling helper.
A constants-only `CyberCellWorld` stand-in supplies otherwise unused material
predicates. A real distant scene-tree body satisfies initialization. No native
World, moving-body contacts, material tick or renderer is included. One 64×64
static chunk contains a bounded checkerboard subset. The sequence installs it,
publishes the identical packet, erases one occupied cell, restores it, replaces
the whole set with opposite parity, then clears it. Shape multiset and occupancy
queries follow eight actual physics steps. [Terrain evidence](evidence/extended-01/terrain-chunk-scaling-01.json).

| Shapes in one chunk | Initial installation | Identical packet | One-cell erase | Restore | Whole-chunk replacement | Clear |
|---:|---:|---:|---:|---:|---:|---:|
| 64 | 0.305 ms | 0.001 ms | 0.126 ms | 0.119 ms | 0.477 ms | 0.334 ms |
| 512 | 37.581 ms | 0.002 ms | 0.960 ms | 0.957 ms | 71.352 ms | 35.538 ms |
| 1,024 | 355.580 ms | 0.002 ms | 2.431 ms | 2.296 ms | 552.561 ms | 304.956 ms |
| 2,048 | 2,353.003 ms | 0.003 ms | 6.341 ms | 6.005 ms | 4,982.855 ms | 2,399.237 ms |

Each entry is the median observed budget-call duration from three processes.
The selected budget is 4.000 ms. Whole replacement plus the first eight outer
steps is 1.289, 75.048, 555.041 and 4,993.090 ms respectively. Installation,
replacement and clear must retain their separate identities; they do different
work. These sparse, high-entropy chunks are adversarial plausible geometry,
not measured everyday terrain frequency or an owner frame-rate prediction.

The accepted bridge already preserves exact unchanged RIDs and removes changed
shapes in reverse index order. A one-cell erase retains all other shapes, and
an identical snapshot performs no chunk update. Its deadline is checked after
an entire chunk operation. Consequently the measurement characterizes a
**cooperative chunk budget**, not an incorrectly implemented hard timer. There
is no evidence here that all terrain is rebuilt on one global static body.
[Accepted bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd).

Exact wrapper source identifies repeated per-shape filter and index work during
individual mutations. The static body does not bypass that path. It is a
plausible mechanism for the sharp complexity knee, but this study has not
profiled its exclusive share. A smaller geometry transaction, a bulk wrapper
operation or a different chunk representation needs explicit query, ownership
and active-contact qualification. Merely checking the deadline more frequently
cannot make an unfinished shape publication authoritative.

## Bounding-box area can bind before owner count

The native probe configures the public M4 limits: sixteen owners, 16,384 local
cells per owner, 65,536 total cells and 512 shapes per body. Four sparse 128×128
parents each hold 256 material cells in 64 disconnected islands. They consume
all 65,536 charged local cells while only four owner slots are occupied.
[Native capacity evidence](evidence/extended-01/native-area-quota-01.json).

Eight consecutive fragment preparations return Capacity with twelve free slots.
The probe verifies unchanged payload, material roles, clocks, geometry revision,
digest and active state after each refusal. The first attempt grows bounded
scratch storage by 65,536 bytes; later refusals reuse it. An explicit authored
deletion of one whole 256-cell parent, followed by retirement, reduces charged
area to 49,152. The same split now succeeds, adding a 16-cell child box for a
total of 49,168; the parent still retains its original 16,384-cell box.

The remaining 768 material cells survive exactly. Three cycles return to the
same 158,416-byte retained baseline after reset. Address/undefined checks pass
two cycles with leak detection disabled. These observations cover frozen
Registry storage and synthetic physics acknowledgements, not full World
transport, process-level leaks or backend teardown.
[Sanitizer record](evidence/extended-01/native-area-quota-address-undefined-01.json).

The implication is architectural: small occupancy does not imply small retained
domain. Parent compaction could recover area but would change local origins,
anchors, transforms, digests, material coordinates and publication ownership.
Increasing the owner count alone cannot resolve this example. Refusal must
remain atomic and mechanically visible as deferred fragmentation.

## Equivalent covers: a useful friction result without a sweeping claim

An unchanged 32×16 solid rectangle, represented by one, 64 or 512 disjoint
rectangles, settles and receives the same 40-cell/s horizontal COM velocity.
The union, mass, inertia, floor, source friction and gravity are held constant.
Over 240 subsequent steps, measured COM travel is 6.490189, 6.491264 and
6.490440 cells respectively, each mechanically repeating across three processes.
[Sliding observations](evidence/extended-01/sliding-cover-01.json).

Macroscopic stopping distance changes little in this selected control. Peak
angular velocity and transient penetration do differ: maximum absolute angular
velocity is 0.023143, 0.011595 and 0.006747 radians/s, and peak penetration is
0.002548, 0.000397 and 0.000183 cells. This is useful negative evidence against
an assumption that high shape count necessarily ruins gross sliding behavior.
It neither selects a packing strategy nor qualifies slopes, corners, impacts,
dense stacks, different material combinations or edited geometry.

## Owner apparatus and remaining execution limits

The [portable source package](owner-package/rr002-structural-owner-20261130-1656.zip)
contains 27 files and has SHA-256
`76c739bdcf889a17e7bd6dc5aa1177be203247ce3d600f7f3d7beeda2e760a16`.
It requires Python 3.10+, Godot 4.7 and the owner's separately verified accepted
addon. It does not include a rebuilt runtime, compiler or native extension.
Fresh extraction passes two bounded Linux research cases, including the
filter-hook and pinned modes. A repeat proves that new evidence does not become
an accidental input to the frozen-source capsule. Windows execution remains an
owner task. [Launch instructions](../../../../tools/rapier_renaissance_002/structural/OWNER-README.txt).

The viewer's JavaScript syntax check passes. Actual browser layout and interaction
could not be exercised: the available Chromium wrapper's executable target is
missing, and the launch attempt is retained as a blocked check. This limitation
does not invalidate the raw mechanical traces, but it prevents a claim of
browser or interactive owner qualification. The viewer records only sampled
subject trajectories; optional load bodies have event/final receipts, not an
invented continuous animation. [Observation procedure](owner-observation.md).

The accepted runtime is unchanged, main is unmodified, and every experimental
alternative remains Draft/HOLD. The new evidence justifies narrower subsequent
research: body-preserving bulk publication, COM-aware contact invalidation,
actual joint continuity, accountable local-area policy and bounded terrain
transactions. It does not select a production replacement or a migration version.
