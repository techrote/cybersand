---
title: PixelFlyers authored structural support
status: Current
document-kind: contract
scope: Aircraft-local support topology and regional functional observations in Aerogenesis II
canonical-for: [pixelflyers-structural-support]
last-reviewed: 2026-12-02
related-documents: [pixelflyers.md, pixelflyers-flight.md, pixelflyers-mass-properties.md]
---

# PixelFlyers authored structural support

Aerogenesis II selectively adopts the separate material-adjacency, structural
support and control-linkage value contracts from AIRFRAME-DESTRUCTION-LAB-001,
frozen donor `91bf50c5aacf6b1bb03afe262fd7c210b0fee6b4`. It applies the bounded
support-projection algorithm inside the existing native `aircraft::Structure`
owner. There is no second mutable material store, structural simulator, flight
force owner or scheduler.

## Authority and reconstruction

The existing material cells continue to determine exact collision rectangles,
mass, centre of mass, inertia, pending parcels and custody ledgers. Authored
support roles, bindings and anchor indices annotate those cells. Revisions
rebuild material connectivity and then project support through anchor-connected
spars/ribs/core/engine cells. Skin and control-linkage cells follow their explicit
support bindings. A skin bridge can preserve material connectivity while failing
to transmit a severed spar's support; a broken linkage can disable control while
its tail remains visibly present and supported.

The native API `configure_support` is an explicit authoring transaction. Roles,
bindings, anchors and regional root/linkage endpoints are validated before
replacement. Cycles, invalid endpoints, duplicate anchors and excess capacity
refuse without changing the accepted state. Annotating a structure adds no
material, physical mass or collider. Geometry and support share one revision.

New standard catalogue aircraft receive explicit spar/rib and control-chain
metadata through `support_authoring.gd`. It recognizes the retained 48-by-24
catalogue region layouts; arbitrary authored structures are not silently assigned
that topology. Metadata is generated only at construction, never repaired after
damage. A removed supporting cell is not automatically replaced by a nearby cell.

Version-two aircraft-local state persists the support metadata and reconstructs
all derived values. Existing version-one snapshots remain accepted under their
original occupancy-based semantics; loading an older save does not silently
reinterpret its construction. Version-one state carrying support metadata refuses.
This is an aircraft-local state extension, not a replacement world save format.

## Regional values and physical consumers

| Value | Meaning |
|---|---|
| `area_fraction` | Present material count divided by originally authored regional count |
| `attached_fraction` | Regional material still in the principal material component divided by authored count |
| `supported_fraction` | Attached material with an intact authored support path divided by authored count |
| `center` | Supported regional centroid when support exists; retained centroid otherwise |
| `drag_center` | Attached regional centroid, independently available to the flight owner |
| `root_connected` | The region's authored structural root retains support |
| `linkage_connected` | Its authored control endpoint retains an intact support chain |
| `control_authority` | Supported fraction when root and linkage are functional; otherwise zero |

All fractions are bounded to zero through one. Native snapshots report
`control_authority_source = native_support_topology` for the new topology. The
historical tail-occupancy proxy remains explicitly named only for version-one
state. The existing flight evaluator consumes the copied values; this native
projection creates no aerodynamic forces. A global propulsion fraction uses
supported functional propulsion regions. The intact catalogue remains at full
support and authority without changing its original geometry or mass.

Extraction clips support metadata to matter actually transferred into each child.
Severed bindings and parent anchors are not regenerated. Unadmitted separated
components remain owned and collision represented, but no longer contribute
parent supported lift or functional propulsion. Existing body and proxy capacity,
preparation, native World placement and ownership contracts still apply.

## Reserved breakup and contact damage

`prepare_fragments(generation, maximum, minimum_cells)` derives copied candidate
parent/child states without mutating the live owner. The host must reserve its
body/shape resources and validate those exact candidate material geometries before
calling `adopt_fragments(plan, current_generation)`. Adoption compares the complete
freshly recomputed plan, including candidate state bytes, generation, revision and
source signature. Modified candidates, replacement generations and stale/replayed
plans refuse with live ownership unchanged. Successful adoption returns exclusive
native child owners. Empty or capacity-limited selections leave unselected matter
with the parent. The original extraction API remains available for legacy callers;
ordinary Aerogenesis II integration uses the reserved seam.

The source signature covers material, original roster, mass scale, region/support
metadata, revision and every custody counter/parcel. It is a deterministic stale
transaction check, not a security guarantee. The physical generation remains
host-owned and is not stored as opaque physics state in the native structure.

`damage_disc` admits a finite nearest-cell removal event: at most 64 cells within
radius 16, bound to the observed revision and source signature. The host derives
the event's point and budget from actual admitted contact observations. Native
selection and removal are deterministic and atomic under existing geometry and
outbox limits. Removed matter remains explicitly owned. This is an authored game
damage operator, not calibrated fracture, fatigue or a claim that solver impulse
is conserved by the cellular representation. Child owners remain eligible for
subsequent admitted impacts. Body retirement, repeated fragments, physical contact
and acknowledged native placement remain ordinary host responsibilities.

## Ordinary application qualification

`godot/tests/pixelflyers/test_airframe_coupled_destruction.gd` exercises the actual
launcher, Main, cellular worker and coupled Rapier host. Its four matched cases
cover an observed native-wall contact changing real aircraft cells, installed
mass and inertia; refused native placement retained across owner reconstruction
and subsequently acknowledged after explicitly accounted obstruction clearance;
and an engine-support cut followed by reserved admission of a coherent child.
The separation case checks both surviving-parent and child centre-of-mass
velocities against the pre-separation translational and angular motion, then runs
both owners for another 48 coupled steps. Material planes are copied through the
existing worker mailbox, with retry if an acknowledgement changes custody while
the copy is in progress. The test never accesses the mutable World directly.
The final course carries an admitted engine child through two separately observed
damage-causing contacts and ordinary geometry replacements, checking its reduced
mass, finite continuing motion and complete per-material custody. The course
contains both native terrain and the surviving parent; its application history
does not classify the collider for each contact.

Set `PIXELFLYERS_DESTRUCTION_SCREENSHOTS` to an output directory when running the
same fixture with a graphical Compatibility renderer. It captures the actual
application framebuffer after the settled separation and second-impact cases,
awaiting `RenderingServer.frame_post_draw` and framing every admitted body.
Each PNG has a JSON receipt containing source-file, native runtime, Rapier and
engine hashes, material/body counts, physical and native publication identities,
camera bounds and image hash. `PIXELFLYERS_SOURCE_COMMIT` can supply the runner's
declared source commit; local file hashes remain independently recorded. Asking
for images on a headless display refuses rather than producing a false capture.
With the environment variable unset, the current 90-check headless gate exercises
all four cases without capture work. The accepted repeated damage events must be
at least 0.2 semantic seconds apart even when the physical cohort is reconstructed.

These fixtures disable gravity and aerodynamic loading to attribute the measured
effects to actual contact, structural reconstruction and transfer. They complement
the separate aerodynamic envelopes and two-impact fragment fixture; they do not
establish arbitrary damaged landing or universal collision protection. A local
development result does not qualify the final packaged Linux or Windows runtime.

## Capacity and limitations

The existing 4,096-cell, 64-cell-side, 16-region, 128-rectangle and eight-fragment
limits remain. Support traversal is bounded by the aircraft-local roster and
cached on geometry revisions; unchanged reads perform no topology scan. This is
an authored planar connectivity abstraction, not calibrated elasticity, fatigue,
finite-element stress or three-dimensional airframe analysis.

The current parcel representation retains material identity and local position,
not native fractional fluid content, temperature, condition bytes or reaction
history. Native return uses the existing default-condition placement operation.
World placement and source acknowledgement cross two stores and are not an atomic
crash-recovery transaction. Duplicate receipts are idempotent within their active
owner generation; a blocked destination remains retained. These limitations are
not changed by topology or the source-bound breakup reservation.

Native regression covers occupied-but-unsupported surfaces, linkage loss,
independent engine support, fragment clipping, reconstruction, invalid support
and unchanged mass/collider properties. Actual flight forces, coupled physical
motion and source-bound Linux/Windows packaging require their separate integrated
gates. Draft/HOLD and owner physical acceptance remain unchanged.

## Structural convergence handoff

The ordinary host owns pause acknowledgement, physical generation, admission of
every candidate body and retirement of the obsolete cohort. The native structure
owns cells, authored support, geometry and material ledgers. The worker alone
reads or changes World material. Breakup plans contain copied values; constructing
or rejecting one does not transfer live material. The committed source signature
is a stale-transaction fence, not a replacement for host physical preparation.

| Remaining boundary | Current behaviour |
|---|---|
| Old aircraft saves | Version-one state keeps its original occupancy semantics. Newly authored supported catalogue aircraft use version two; restore never silently upgrades old construction. |
| Tiny or excess disconnected components | Components below the coherent admission minimum, or beyond admitted capacity, remain source-owned with exact parent collision and mass. They do not become independent falling rigid bodies until admitted. Removed cells already enter the retained outbox. |
| Complete impact erosion | The application caps contact removal below the final occupied cell so a material owner is not silently destroyed. Complete automatic retirement of a last-cell remnant is not implemented. |
| Settled coherent fragments | They remain ordinary bounded actors; automatic settled-fragment conversion into native World matter is not implemented. Explicit scene teardown retires all physical owners. |
| Structural failure law | Authored connectivity and measured-contact bounded removal are implemented. Elastic deflection, calibrated strength, fatigue and aerodynamic stress fracture are not implemented. |
| Native return motion | Coherent children inherit translation, angular motion and local COM-point velocity. Tiny native placement carries material identity and position, not the parent's full momentum, kinetic energy or angular state; exact mechanical conservation is not claimed. |
| Native chemistry | Only existing pair reactions that preserve the World source are admitted. Source-consuming reactions require a separate atomic two-owner transfer contract. |
| Physical reconstruction cost | Geometry values are revision-cached, but ordinary damage reconstructs the admitted physical cohort through the retained-World boundary. Large-world impact latency needs its own measurement. |

Local development evidence is retained in
[`aerogenesis-002-native-support.json`](../research/pixelflyers/evidence/structures/aerogenesis-002-native-support.json)
and
[`aerogenesis-002-coupled-destruction-development.json`](../research/pixelflyers/evidence/structures/aerogenesis-002-coupled-destruction-development.json).
The first binds the native/bridge and isolated two-impact witnesses; the second
records the actual ordinary-host four-case campaign and retained fixture-negative
results. Both identify the local compiler drift and require the final hosted
source-bound package campaign. Neither is physical owner Windows acceptance.
