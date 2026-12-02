---
title: Rapier production convergence
status: Current
document-kind: guide
canonical-for: [rapier-production-convergence, rapier-production-adoption]
scope: Draft/HOLD production candidate, source selection, integration boundaries and owner acceptance
keywords: [Rapier, production, owned session, reconstruction, ObjectShard, Windows]
last-reviewed: 2026-12-02
related-documents: [../architecture/rapier-owned-physics-sessions.md, rapier-adversarial-lab.md, ../architecture/rigid-body-and-cellular-coupling.md, ../reference/level-saves-and-replay.md]
---

# Rapier production convergence

**Draft/HOLD.** [Principal PR #863](https://github.com/techrote/cybersand/pull/863)
implements RAPIER-PRODUCTION-CONVERGENCE-002 under
[programme #840](https://github.com/techrote/cybersand/issues/840), on
`integration/rapier-production-convergence-002`. Accepted main
`7b991938a2b66e3d82e062873eac654eada02282` and its maintenance corrections remain
in ancestry. Physical Windows 11 / Ryzen 5 5600X / TITAN RTX acceptance is pending.
Hosted passes and individual evaluator observations do not authorize merge or Ready.

## Source selection

| Input | Selected checkpoint | Adoption |
| --- | --- | --- |
| Architecture #825 | `98e8bd06eca11b4ef47d6bad99cc9492c37f1d15` | Owned session, workshop, qualification and frozen synthesis evidence |
| Adversarial closure #854 | `c6c5a7c50bf7ec787e2fbf28c8facc0e4809e16e` | Complete 106-case catalogue and original reader; expectations retained |
| Backend repair #856 | `9a34a2041fe9dd3b0f72eb8a0c7fc2df5458f520` | Cumulative selected-backend corrections and external resource apparatus |
| Production preflight #846 | `78ebe913ffc90481b4dd3771a5215ef00e3ad599` | Original executable preflight and evidence |
| State continuity #857 | `e0e67d195b9773f8afc9db8e2a734d27c72fd027` | Requirements and limits; supported state independently implemented and qualified |
| Joint machinery #858 | `dc6ddb39eab889b654915554e05e80f66926aa25` | Requirements; no wholesale feature import |

Godot remains **4.7**, addon **0.35.2**, Rapier2D **0.35.1**. The cooperative BVH
correction remains mandatory. The separate #855 migration is not a dependency.
Repository-selected runtime files remain unchanged. Candidate libraries are
explicit overlays in disposable projects and evaluator packages, admitted only
with exact engine, compiler, lock, patch, artifact and source-input identities.

The [backend production record](../../research/rapier-backend-repair-001/PRODUCTION.md)
describes repaired shape ownership, query views, capture and fixed-target CCD,
plus effective-mass and query-reuse corrections. Actual force, impulse and torque
response is required; getters and consumed queue entries alone are insufficient.

## Ownership and ordinary Workbench

The [owned session contract](../architecture/rapier-owned-physics-sessions.md)
defines one main-thread authority for each manually stepped space. Commands carry
values, generation, sequence and target step. One bounded retained envelope
provides explicit backpressure. Admission, retention, dispatch, completed
publication and observed physical effect are distinct.

The ordinary [Workbench bridge](../../godot/scripts/workbench_physics_bridge.gd)
uses the owner with `--rapier-production-owned`; its explicit compatibility route
preserves existing scheduling. Both routes reserve exclusive space leases. Main
checks terrain, owner and actor readiness before consuming native response or
applying controls. A turn that fails to complete exactly one integration is
quarantined until World replacement. It cannot falsely publish completion or
repeat partial delivery through an ordinary resume.

The [actual Workbench fixture](../../godot/tests/test_rapier_production_workbench.gd)
uses the real native worker and six authored heterogeneous actors with their
articulated physical cohort. Refusal and omitted-step controls exercise Main
itself, followed by replacement and shutdown. Independent
[wrench witnesses](../../godot/tests/test_rapier_production_delivery.gd) measure
linear and angular response and deliberately omit, duplicate or misdirect commands.

Terrain replacement prepares resources before swapping installed geometry.
Partial allocation failure retains prior terrain and explicit backlog. Cleanup
attempts each resource independently and records unresolved retirement. The
**32,768 rectangle cap** is unchanged.

## Capture and reconstruction

The [semantic helper](../../godot/scripts/rapier_semantic_reconstruction.gd)
prepares supported state in a private inactive World. It preserves logical IDs,
rectangular/circular compound geometry, authored mass/inertia/centre of mass,
pose, velocity, sleep, static anchors, limited/motorized pins and damped springs.
Replacement compares the previous capture again, including same-step edits.
Malformed, stale, unsupported, partially allocated or tampered candidates refuse
before destroying the active assembly.

The [real-engine suite](../../godot/tests/test_rapier_semantic_reconstruction.gd)
checks finite continuation, actual constraint response, first reconstructed input,
omitted-joint negative controls and complete retirement. This helper reconstructs
only geometry and topology it owns. It does not serialize opaque solver caches,
arbitrary scenes, imported terrain, native ownership or material/cargo ledgers.
Existing save schemas are unchanged. Full application capture additionally needs
an honest native/material/contact frontier: pending effects must remain represented
or cause explicit refusal. Capture may not hide an integration step.

## Qualification and performance

[Application qualification](../../tools/rapier_production/qualify_application.py)
binds committed application bytes to an authenticated candidate library, stages
tracked source, executes real consumers and checks immutable inputs afterwards.
Positive terminal receipts are required. Failures remain in their original logs;
a case subset cannot qualify a distributable package.

[Four-way coupled measurement](../../tools/rapier_production/run_coupled_matrix.py)
compares accepted-main legacy and current owned sources with selected and repaired
backends. The [frozen matrix](../../tools/rapier_production/workload_matrix.json)
includes populations, cold/active/settled phases, articulation, native computation
and geometry mutation. These headless application-shaped fixtures are not graphical
application FPS. Physical trace comparison and full latency distributions accompany
throughput; mismatched traces cannot establish a speedup.

Retained #856 evidence remains 336 valid coupled processes, 84 paired checks and
60,480 measured ticks, Windows median throughput ratio approximately 1.006 and
an adverse Linux repeat approximately 0.956. New evidence does not erase that
repeat. Retained allocator capacity alone is not a leak; thread presence alone
is not useful solver parallelism.

Original #835 totals remain **620 executions, 26 FAIL, 7 DEGRADED and 42
CONTROL_INVALID**. New observations provide additive dispositions of identified
failures. The complete #854 successor remains even where narrower controls pass.
Dynamic transverse-target and thin-wall CCD require separate applicability and
failure records; fixed-target correction does not close all CCD.

## Downstream adoption

| Consumer | Shared interface | Remaining application work |
| --- | --- | --- |
| ObjectShard M4 | Generation fences, staged replacement, shape retirement, capture refusal | Material admission, damage and obstruction recovery; Structures stays disabled by default |
| Pixelboats | Offset wrenches, completed observations and native response frontier | Water law, momentum approximation and cargo/material ledger |
| PixelTanks | Sole transaction owner, terrain preparation and bounded retirement | Suspension, traction, footprints and native-work laws |
| PixelFlyers | Actual application-point response and cold mass readiness | Aerodynamics, structural damage, fragments and remaining CCD boundaries |
| Megaflora | Separate worker pools and bounded geometry/command custody | Vegetation mechanics and material ownership transitions |
| Thermal Renaissance | Exact state preservation and ownership acknowledgements | Thermal/chemical constitutive laws and exchange schema |
| Mainline performance | Matched source/runtime comparisons and latency distributions | Platform regressions and physical owner experience |
| Web Renaissance | Value interfaces, capture refusal and main-thread ownership | Actual Web build/runtime qualification |

Material-conservation receipts do not establish energy conservation. Native World
remains cellular authority. This mission does not absorb the consumer feature stacks.

## Reproduction and acceptance

The [backend workflow](../../.github/workflows/rapier-production-backend.yml)
builds exact selected sources on Linux and Windows and runs the retained
162-observation oracle plus new physical witnesses. Original artifacts, failures,
compiler identities and runtime hashes are preserved. The principal PR records
actual completed run IDs, package hashes, extracted execution and unresolved
failures. In-progress and unexecuted jobs are not acceptance evidence.

Owner evaluation covers ordinary Workbench progression/input, structural mutation,
collision/CCD, sleep/wake, articulation, material coupling, bounded reconstruction,
repeated replacement, sustained performance and shutdown. Visual/play observations
remain separate from objective hosted checks. Keep Draft/HOLD until explicit
physical-owner acceptance; do not automatically merge.
