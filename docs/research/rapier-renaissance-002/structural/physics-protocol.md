---
title: Structural mutation research protocol
status: Current
document-kind: reference
scope: Registered controlled physics-only research experiments and interpretation limits
canonical-for: [rr002-structural-physics-protocol]
last-reviewed: 2026-11-30
related-documents: [README.md, outage-and-evidence.md, ../methodology.md]
---

# Controlled mutation protocol

## Questions and controls

The primary causal question is whether a local occupancy change causes expensive body-wide interface work, and whether reducing that work also preserves the required mechanical behavior. The control is the unmodified public ObjectShard bridge, frozen byte-for-byte. The accepted repaired Rapier library is loaded without recompilation or worker overrides.

The partitioned-solid family represents the same `32 × 16` occupied region with 1, 16, 64, 256 or 512 disjoint rectangles. Every partition has identical unit-cell mass, centre of mass and intrinsic-plus-offset inertia. Erasing local pixel `(0,0)` changes neither the floor-facing surface nor the remaining pixel velocities at the instant of deletion. It isolates representation cost. **The canonical native packer would encode the intact solid in one rectangle; the 512-way cover is a controlled interface stress specimen, not an assertion about ordinary native output.**

The canonical-perforated family provides a complementary connected structural mask whose exact equal-run packer produces 64, 256 or 512 rectangles. The 512-shape case is a `64 × 32` connected plate with thirty one-cell holes on every odd row. It occupies 1,568 cells, fits the attached M4 area/shape bounds, and retains a connected structure after the same corner edit. Size and mass change across this family's counts; use the partitioned family for strict equivalent-geometry comparisons and the natural family for application plausibility. Native-source agreement is a separate check.

## Registered variants

| Variant | What changes | What it can establish |
| --- | --- | --- |
| `unchanged_control` | Republishes identical revision and packet | Fixed receipt/readback overhead and settled drift control. |
| `full_replace_wake` | Exact current public source | Primary mutation control. |
| `full_replace_restore_sleep` | Restores the pre-edit sleep flag after current installation | Negative historical-policy witness; never an optimization candidate. |
| `staged_full_replace_wake` | Unique-anchor generated override adds phase clocks | Separates reserve, remove, add, mass/readback, state write and free stages; timers can perturb execution. |
| `reverse_full_replace_wake` | Removes all shapes from highest server index downward; recreates all | Tests index/shift bookkeeping without retaining old shape identity. |
| `exact_diff_wake` | Reserves/adds/removes only the exact rectangle multiset difference | Tests local installation while retaining mass/COM/pose/wake semantics; contacts may still be invalidated. |
| `detached_full_replace_wake` | Temporarily removes the body from its space while replacing all shapes, then reattaches | Tests attached-space bookkeeping; materially different body/contact lifecycle, no joint qualification. |

The generated source and all original sources are archived before execution in a content-addressed capsule. The source-control file is unchanged. Exact-diff mode keeps the native packet order and actual server order separate and verifies both the rectangle multiset and real per-index backend readback.

## Mechanical observations

Resting mode uses source gravity156, friction0.78, zero bounce and cast-shape CCD. The private space contains a static floor and one body. After 600 fixed `1/60` steps, the mutation is followed by 240 steps. The apparatus records actual pre-edit sleeping state rather than assuming600 steps always suffice. An independently prescribed free-spin mode uses zero body gravity, initial velocity `(5,-2)` and angular speed `.25`; its default protocol uses120 before/after steps.

The exact cell-union oracle checks disjointness, coverage hash, mass, COM and square-cell inertia in Python; GDScript recomputes moments independently with row-major scalar-double accumulation before sending them to the backend. Every trace contains source/runtime identities, rectangles, both oracles, retained RID count, real shape/mass installation receipt, pose, velocity, angular speed, sleep, kinetic energy and angular momentum about the world origin.

Floor penetration is the greatest transformed rectangle-corner height below the known floor plane. It is a geometric support witness, not a complete arbitrary-contact penetration metric. Reported contacts are capped32 by source configuration and must not be called the total manifold count. Repeated poses and rotation over the settled/post-edit windows reveal drift and jitter. Immediate velocity error is measured against the rigid-field COM correction; after deletion, total remaining momentum is not expected to equal that of the deleted domain.

## Timing and interpretation

Each trial uses a fresh Godot process. Count/variant order reverses on alternating repetitions. Setup, mutation, first subsequent Rapier call, query flush, outer bridge steps and shutdown are separately recorded. The consequential transition measure is installation plus the first eight subsequent outer bridge steps, alongside the full trace. This guards against claiming improvement by moving work from installation into the next solver or query interval.

The source bridge times the real Rapier step and query flush. The apparatus's per-frame body/mass/geometry observer runs outside those timing intervals, but still consumes CPU and can influence scheduling/cache state. Microsecond clocks quantize small operations. A ratio based on a few microseconds is less informative than a large reproducible stage difference. Three counts do not establish a fitted asymptotic law; source loop structure and measured stage behavior must remain separately labeled.

No native cellular work, main scheduler, dynamic material boundary, other actor, fluid, joint, renderer or owner Windows hardware is present. Variant quality on one resting body cannot establish quality during dense contact, slopes, repeated edits, articulated machinery or live M4 ownership. Those are successor workload controls, not silently assumed consequences of a fast isolated result.

## Reproduction and retention

Run `tools/rapier_renaissance_002/structural/run_physics.py --help`. Supply exact existing Godot and accepted Rapier paths and a new output filename; existing evidence is never overwritten. The runner requires only Python standard library plus Godot/Rapier. It checks frozen source hashes, Godot version and platform library SHA. Native extension, compiler and Git are not runtime prerequisites.

The output JSON is atomically updated after every trial, and every raw trace is compressed separately with a checksum. An execution failure remains a failure record; geometry receipt success does not erase a failed import, timeout or missing trace. During this mission measurements are first written under durable scratch storage, then committed into the research archive. The package is an experimental research instrument, not a production evaluator.
