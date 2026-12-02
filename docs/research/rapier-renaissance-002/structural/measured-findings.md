---
title: Structural mechanics — retained experimental findings
status: Current
document-kind: reference
scope: Draft/HOLD retained structural research evidence; no production qualification
canonical-for: [rr002-structural-measured-findings]
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - physics-protocol.md
  - native-protocol.md
  - requirements-and-opportunities.md
  - outage-and-evidence.md
---

# Structural mechanics: measured findings

**Disposition: Draft/HOLD.** These are bounded research observations on the hosted
Linux machine. They do not qualify a production change or establish performance
on the owner's Windows Ryzen 5 5600X. Accepted main is
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`; the unmerged ObjectShard bridge and
native source are pinned to `eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`.
Every trial uses the accepted repaired Rapier binary with SHA-256
`566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`.
The [raw evidence directory](evidence/recovered-01/) contains runtime identity,
source capsules, exact rectangle packets, failures, per-step traces and checksums.

**Qualification added after these initial trials:** repeated erosion and a
constant-geometry Cargo control expose COM-dependent support errors with retained
contacts. A pinned fixture demonstrates actual constraint loss during detached
replacement despite a surviving nominal PIN. Read the
[contact findings](contact-refresh-findings.md) and
[extended findings](extended-findings.md) before interpreting any timing gain
below as an engineering opportunity. Initial single-edit receipts remain valid
for their narrower scope; neither experimental method is production-qualified.

## The expensive transition is shape installation, with a strong complexity dependence

The controlled fixture holds one body's 32×16 occupied solid union, mass,
centre of mass and inertia constant while partitioning it into 1, 64, 256 or
512 nonoverlapping rectangles. It settles for 600 fixed steps; one top-left
cell is removed, followed by 240 steps. This is an isolation experiment:
the native canonical packer would represent the intact solid with one rectangle.
Three process-isolated trials per variant/count retain bounded contact features
as well as body readbacks. All shape/mass/space/mode/gravity checks passed.

Median wall times in milliseconds, including geometry installation and the
first eight subsequent bridge steps, are:

| Initial rectangles | Original full replacement | Exact rectangle delta | Detached full replacement |
| ---: | ---: | ---: | ---: |
| 64 | 2.650 | 3.116 | 2.715 |
| 256 | 18.839 | 5.485 | 10.935 |
| 512 | 84.474 | 16.292 | 15.130 |

At 512 rectangles, installation alone is 70.621 ms for the original bridge,
3.549 ms for the exact-delta research variant and 2.672 ms for detached full
replacement. The first-eight-step totals prevent deferred backend work from
being silently omitted. The 64-rectangle result supplies a negative control:
the additional delta bookkeeping does not yield a measured total-transition gain
there. Three trials establish the size of these particular effects; they do
not establish an asymptotic law, a general optimum or a frame-rate projection.

The instrumented original replacement measured approximately 35.867 ms clearing
old shapes and 35.884 ms adding new shapes at 512. Reverse-index removal retained
an approximately 34.819 ms remove stage and 34.958 ms add stage. This makes repeated
front-of-vector shifting an insufficient sole explanation. Independent source
review found repeated per-body filter scans during every shape change; the
computational dossier documents that mechanism at the exact accepted addon
revision. Timings do not separately attribute CPU cycles to those scans, memory
allocation, collider construction or narrow-phase invalidation.

The exact-delta variant preserves shape RID identity for unchanged rectangles;
that fact does **not** establish preservation of contact manifolds or body-level
caches. It still writes authoritative mass properties, pose and wake state.
The detached arm preserves occupied geometry, mass properties and final space
membership in these fixtures. Later constrained cases reject it without explicit
pin reconstruction, and sustained contact reveals a separate COM-refresh
requirement for retained geometry. It is an experimental countercontrol, not a
proposed production patch.

Source evidence and retained results:
[resting experiment](evidence/recovered-01/physics-rest-recovered.json),
[checksum-verified analysis](evidence/recovered-01/physics-analysis-recovered.json).

## A connected mask reaches the current 512-shape boundary naturally

A second fixture uses a 64×32 connected perforated plate with 1,568 structural
cells. Its horizontal-run cover contains exactly 512 rectangles. The independent
Python cover and the executed frozen native Registry agree byte for byte on the
rectangle packet. Removing the same corner cell preserves 512 shapes. This
fixture supplies an application-shaped countercontrol to the artificial
partition experiment; it fits the public attached M4 area and shape limits.

Three trials per variant measured median install-plus-eight-step totals of
77.802 ms for original replacement, 14.320 ms for exact delta and 11.543 ms for
detached replacement. Corresponding installation times are 70.243, 3.374 and
3.032 ms. Reverse removal totals 86.712 ms. Maximum post-mutation floor
penetration for the waking original/delta/detached arms is 0.0000153 cells in
these trials. The unchanged control remains sleeping and motionless; its
median observation/install-plus-eight-step total is 1.790 ms.

The geometric family differs in mass and size from the controlled 32×16 body;
the experiments are reported separately. Shape count is a useful predictor of
interface work here, but contact layout and shape extent still matter.

[Canonical geometry physics results](evidence/recovered-01/physics-natural512-recovered.json),
[executed native cover agreement](evidence/recovered-01/native-geometry-recovered.json).

## Restoring the old sleeping state is an invalid shortcut in this experiment

A deliberately experimental arm replaces every collider and restores the
body's previous sleeping flag instead of retaining the source wake policy.
It produces maximum floor penetration of 5.635, 3.998, 3.000 and 2.221 cells
at 1, 64, 256 and 512 rectangles respectively. The canonical perforated plate
reaches 2.051 cells. These are retained negative results, despite successful
shape and mass readbacks. They demonstrate why installation correctness and
lower interface cost are inadequate mechanical qualification on their own.

The source wake policy remains unchanged in every other arm. Whether the defect
arises from sleeping-island/contact rebuilding order or another backend state
transition needs a narrower diagnostic. The experiment does not justify a
general claim that sleeping is unreliable or that a backend version fixes it.

## The source centre-of-mass velocity transfer passes a free-spin witness

Twenty-seven fresh trials use one freely moving body at zero gravity,
velocity (5, −2) cells/s and angular velocity 0.25 rad/s. Original replacement,
exact delta and detached replacement are each tested at 1, 64 and 512 rectangles,
with three trials and 120 steps on either side of the edit. All trials report
zero readback error against the implemented rigid-field centre-of-mass velocity
shift. Mass and inertia decrease as one material cell is explicitly erased.
The lost material's momentum and energy must be accounted for before calling
the surviving body's change a conservation defect.

This test has no joints or active contacts. It verifies one immediate transfer
invariant, not arbitrary fracture conservation or long-running determinism.
The trace retains angular momentum about the world origin and kinetic energy
so later analyses can distinguish finite-precision transport drift from the
intentional removal of mass.

[Free-spin results](evidence/recovered-01/physics-free-spin-recovered-02.json).

## Native geometry work includes substantially more than rectangle packing

The frozen native source runs without Godot or Rapier using explicitly synthetic
physics acknowledgements. Fourteen masks retain exact cover, nonoverlap,
independent mass/centre-of-mass/inertia and mutation atomicity checks. Initial
checkerboard and seeded corrosion fixtures that exceed 512 rectangles return
the expected Capacity outcome. They are successful refusal tests, not admitted
simulation workloads. A separate 4,096-shape storage experiment is prospective
and does not describe the attached M4 limit.

For the same 4,096 occupied cells, the following control observations use
30 measured iterations after one warm-up:

| Bounding box | Initial geometry median | Per-shard retained capacity | Scope |
| --- | ---: | ---: | --- |
| 64×64 | 135.269 µs | 149,400 bytes | Attached M4 bounds |
| 128×128 | 181.500 µs | 584,088 bytes | Attached M4 bounds |
| 256×256 | 425.328 µs | 2,322,840 bytes | Prospective storage variant |

The 64 and 128 cases use the same registry admission configuration. Retained
capacity is the Registry's own vector-capacity accounting, not process RSS.
Registry scratch and per-shard capacity are reported separately in raw data.
The 256 case explicitly increases maximum per-body area; it cannot establish
an existing M4 gameplay cost. Sparse parent bounding boxes are nevertheless a
real scaling dimension independent of occupied mass or rectangle count.

An independently identified research source copy times six phases. On the
512-rectangle perforated fixture, median initial rectangle construction is
4.128 µs, connectivity 11.231 µs, mass/inertia 6.883 µs and digests 51.507 µs.
The source's aggregate geometry timer therefore must not be described as
"rectangle packing time." On the prospective checkerboard, digests take
122.059 µs versus 11.978 µs for rectangle construction. This is an instrumentation
variant with clock overhead, different process timing and a preserved source
capsule; it establishes a useful cost decomposition, not a production speedup.

The existing batch operation preflights a final cover and reuses it during the
coherent rebuild. On the solid64 32-cell erase, batch median is 136.551 µs;
32 sequential accepted erases take 4.694 ms and perform equivalent final work.
This is evidence supporting an **existing** transaction feature. It is not a
new batching implementation or justification to coalesce semantically separate
steps without preserving ordering and interaction behavior.

[Native controls](evidence/recovered-01/native-geometry-recovered.json),
[phase instrumentation](evidence/recovered-01/native-geometry-phases.json),
[address/undefined sanitizer controls](evidence/recovered-01/native-address-undefined.json).

## Admission is a transactional mechanical property

For the 512-shape perforated plate, a selected 32-cell erase batch ends at 506
rectangles and is admitted. The same erases issued singly encounter 513 required
rectangles at the fifth operation, after four accepted edits, and return Capacity.
The experiment verifies the refused edit leaves the prior state unchanged.
The batch and sequential cases therefore perform different work; no speedup
ratio is reported for this pair. A geometry policy must specify whether admission
applies to each intermediate public transaction or only an explicitly authored
batch endpoint. Raising or bypassing the cap would remove this protection
without answering the mechanical or computational question.

The 64-island lifecycle fixture reaches the 16-owner M4 limit after 15 splits.
The surviving parent retains 49 disconnected islands in one compound body,
so capacity changes mechanical independence even when ownership remains
correct. Explicitly deleting and retiring a child allows further splits.
The deletion is recorded as deliberate material removal, not conservation.
A separate 64-slot storage configuration permits all 63 splits and is labeled
prospective throughout.

## Fragment transfer preserves ownership; reference kinematics close independently

Six cases compare 32×32 and 128×128 parent boxes, with 16 slots, capacity recovery,
or a prospective 64-slot allowance. Each repeats three full create/split/reset
cycles. The fixture has 256 structural cells, four Sand cargo cells and four
Smoke products. Exact original-coordinate payload/role/schedule tuples are
conserved across transfer without duplicate owners. Reset disposal counts and
stale-handle rejection are checked. The executed implementation is the frozen
Registry; the velocity-transfer calculation is an independent source-informed
reference, not an executed coordinator or Rapier result.

For pure splits, comparison against original unit-cell momentum, angular momentum
about the world origin and kinetic energy closes within approximately
1.6×10⁻¹⁵ relative error in this fixture. Across recovery cases including explicit
deletions, worst per-operation relative closure error is 1.4×10⁻¹³. These numbers
describe floating-point identities checked by the apparatus; they are not owner
quality thresholds. Unit-cell intrinsic inertia 1/6 is included.

At 16 slots without retirement, peak Registry retained capacity is 269,881 bytes
for the 32 box and 814,501 bytes for the 128 box. After every reset both return
to the same 158,416-byte retained allocation plateau. The prospective 64-slot
cases plateau at 178,384 bytes after reset. Three cycles can detect immediate
growth or stale ownership in this fixture; they are not a leak or longevity
qualification. Median aggregate split commits for the 63-split pure case rise
from 0.795 ms at the 32 box to 6.629 ms at the 128 box, illustrating the cost of
retained parent extent with equal material and island counts.

[Lifecycle raw records](evidence/recovered-01/native-lifecycle-recovered.json).

## Failed experiments and execution limits remain visible

The initial free-spin attempt executed zero trials because headless editor
staging exited −6 with an editor singleton error. The previous staging command
used `--editor --quit`; Godot's documented command help supplies `--import` for
waiting until import completes before exiting. The runner now uses that bounded
mode, and the repeated free-spin experiment completed. The exact cause of the
editor failure is unresolved; it is not attributed to physics. The failed record
remains in [the archive](evidence/recovered-01/physics-free-spin-recovered.json),
and the analyzer reports it as an experiment/staging failure rather than
silently omitting it.

The earlier executor reset lost pre-recovery raw files; their printed aggregates
are retained only as transcript-derived historical evidence. Every number in
this page comes from the newly retained `recovered-01` files. Address/undefined
sanitizers passed the 14-mask native suite; leak detection was explicitly disabled
and no leak qualification is claimed. Measurements use one hosted machine,
coordinated CPU windows, tiny replication counts for Godot and fixed seeds.
Rendering, actual native cellular coupling, live owner interaction and dense
multi-body constraints are outside these particular physics fixtures.
