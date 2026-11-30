---
title: RR002 recovered evidence and comparability inventory
status: Current
document-kind: reference
canonical-for: [rr002-recovered-evidence]
scope: Source-pinned historical and concurrent research inventory; Draft/HOLD, no transferred production qualification
related-documents: [README.md, source-identities.json, workload-atlas.md, backend-requirements.md, computational/README.md, structural/README.md, hydromechanics/README.md]
last-reviewed: 2026-11-30
---

# Recovered evidence and comparability inventory

The repository already contains useful physical experiments, owner observations,
stress runners and timing apparatus. Their strongest reusable assets are their
fixtures, ownership assertions, source manifests and carefully defined clocks.
Their numerical results remain attached to the original source, runtime,
hardware, workload and measurement window. This inventory is **source and record
inspection**, not a rerun or independent certification of every historical raw
record. New RR002 measurements live in the three dossiers and application
evidence archive.

The primary reference is accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. The
[initial programme snapshot](source-identities.json) records the contemporary PR
states and frozen heads. A GitHub test-merge SHA is not evidence that a PR landed.
ObjectShard, Pixelboats, WB800, Netgraph and Web evidence therefore remain
separate sources. This investigation does not import those implementations into
the accepted application or alter their active branches.

## Inventory

| Evidence family and inspected record | Original identity and status | Useful apparatus or finding | Comparability limits and intended RR002 use |
| --- | --- | --- | --- |
| [Physics characterisation runbook][pchar-runbook] and [9 September audit][pchar-audit] | Audit source is clean main `ab4851e9e6a3ee182aba1a31a8f66d135e87df3a` plus its retained local characterisation delta. The audit preserves source/artifact manifests. Its Windows Rapier SHA starts `4e26ffa7`, which differs from the currently accepted repaired `b54e54bd` binary. | Fresh-world powder exchange, deep beds, hard-floor controls, excavation, re-entry, delayed samples and duplicate-delivery fixtures; analytical descriptors and failure retention; native, Godot, asynchronous, fallback and actual-browser lanes. | Historical `seed` labels translate coordinates and alter prescribed fixture layouts; they do not introduce an independently seeded engine PRNG stream. Native and integrated-body lanes have different ownership and timing scopes. September masked-material and thin-barrier defects were subsequently addressed by REM002; preserve them as historical causal evidence, not current defect claims. |
| [Current rigid-body/cellular contract][coupling-contract] and [REM002 integration forensics][rem002] | Contract read at accepted `2e8d81dd`; REM002 audit dated 24 September. These records postdate the September characterisation. | Native cells remain authoritative; transient body masks are separate; unresolved payload remains stored; bounded material ejection validates the path; hard-surface contacts belong to Rapier; bounded granular support is rebuilt from current stored material. | The earlier masked-cell Wall proxy and endpoint-only thin-floor ejection findings are superseded within the repaired contract. Generic body-response age eight is not the ordinary Workbench age-one contract. Bounded support fixes do not establish general granular mechanics, arbitrary-shape buoyancy or an SI-calibrated force law. |
| [Profiling and observability runbook][profiling] | Current source at `2e8d81dd`; individual older profiles retain their own source/toolchain identities. | Native phase counters, worker counts, dirty/copy/upload observations, workload construction and baseline discipline. | A native `World::tick`, native-adapter call, inclusive coupling region, PhysicsServer step, publication region and callback interval are different measurements. CPU-side upload submission is not GPU execution. Counter names alone do not prove that counts are unique chunks or concurrently runnable workers. |
| [6 November coupling-lockstep feasibility][lockstep] | Preregistered source `f5ef221b79782935fa5e6fcdb355550ff1805786`, runner `5923179f…`, later amendment `a56e3f87…`; Windows owner machine and WSL2 on that machine. The accepted repaired Rapier hashes match the current reference, but the native artifacts and application source are older. | Per-tick body bits, native physical hashes, repeated worker configurations, first-divergence classification and explicit asynchronous controls. A platform-angle conversion discrepancy was isolated before an exploratory double-precision repack control. | Same Rapier bytes do not imply the same native or application workload. The report corrects a vacuous initial final-state/content field; complete per-tick physical/body records and the amended oracle have different evidential roles. Bounded same-host/cross-platform agreement is not a universal deterministic-backend guarantee. |
| [6 November Stress Canvas investigation][stress-canvas] | Experimental source `6f719f04…` plus local changes and a local Windows native DLL, not a published accepted runtime. | Material-rich 2048×1024 authored scene, physical barrels, reactive activity, capacity/admission checks and separate native/host construction timing. It exposed duplicate core accounting and repeated immutable-summary copying in that historical source. | Those repaired construction costs are not automatically current bottlenecks. The historical native harness used the default Water kernel whereas the Workbench path used its own gameplay configuration; similar cell pictures do not make their computational workloads equal. Some scratch profiling drivers were not retained as reusable repository assets. |
| [PUBPRES mainline convergence][pubpres] and [completion-clock audit][completion-clocks] | PR #767 merged as `ac17b84c269614e161a387eca255b3d8d199de12`; positive owner application record `9f2127256a555d177536cbb5fad2be7dcb322c8e`. Separate reconciliation and paired-campaign sources are named in the audits. | Physical actor continuity, published-pose ownership, render/picking correspondence, all-parts clearance observations, worker retirement and source-bound completed-step clocks. Owner TITAN RTX observations complement hosted automation. | Earlier actor strobing and incomplete clearance are retained failures, not current accepted behavior. Owner approval of one source does not automatically qualify a subsequent merge. Completion-hook upper bounds, source completion stamps, native ticks, material publication, presentation and scanout must remain distinct. Equal clock definitions do not make unequal physical traces comparable. |
| [Native empty-derived experiment][empty-derived] | Historical, unselected PUBPRES candidate against occupied-bounds source `27a08efb…`; its original controls and rejected timing populations remain scoped to that candidate. | A derived certificate can avoid redundant dry-data work while preserving original settlement, refill, support, head/depth and phase behavior. It provides a useful exactness-oracle pattern. | It is not the RR002 variant that retains a mask and thereby omits Wave work/round advancement. Registered worker mismatches and adverse timing controls prevented promotion of some historical comparisons. No performance result is transferred to current main. |
| [PERF-ENGINE-001 interim][perf-interim], [001C qualification][perf-001c], [001D results][perf-001d] and [candidate handover][perf-handover] | Frozen #804 head `ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19`, Draft/HOLD, based on accepted `2e8d81dd`. Windows 11, Ryzen 5 5600X, TITAN RTX; local diagnostic native builds and scratch application variants, explicitly not CI runtime custody. | Cold/settled Wave separation, actor-mask and worker sweeps, eight-channel differential oracles, epoch-wrap controls, real worker-poll traces, fixed-condition and interleaved workload campaigns. L1/H2 isolate a Windows polling-granularity problem in the observed lapse windows. | External owner-machine evidence, not RR002 measurements. Initial unmatched actor-mask timings are explicitly superseded by the fresh 001D matrix. The Windows timer-policy trigger remains unresolved. Later handover retracts an unmeasured zero-power-overhead implication and retains idle/active CPU and churn qualification gaps. Native large-world results do not demonstrate a graphical playable-world capacity. |
| [WB800 admission handover][wb800] | #800 frozen head `485cb89e7e50bdddb7681abfc6b271ed430cfc84`, Draft/HOLD. Evaluated application `87fe0b7aa5d79bf5ed9c74c05d07816faf578bf1`; comparator `68f08f8081c5d8ee31e494211605ad880e089813`. Local B/C native artifacts are separately hashed. | Token-bound preparation, terrain installation, adoption, retained hashing and retired-release phases; B-C-C-B runner; compact results/identities; bytewise digest witness. | Admission latency differs from steady simulation throughput. Local source-level gains are not accepted runtime publication, extracted-package validation or owner acceptance. The report explicitly says its 250 ms objective remains unmet. That historical objective is not adopted as an RR002 backend requirement. |
| [Workbench Netgraph 002 disposition][netgraph] | #796 frozen archive head `16ec87059af34637e33e438fa556a6f6792d2689`; actual evaluated application `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`, request epoch 10. Draft/HOLD with REPAIR disposition. | Explicit unavailable values, copied-owner observations, bounded histories and callback rings, separate native/physics/publication rates, zero-work Off mode and registered observer-cost campaigns. | The legacy `observer_cpu_mean_ms_per_frame` field is elapsed observer wall-region time divided by actual callbacks, not OS CPU utilization. Nested collection/draw scopes cannot be added twice. Linux software rendering and Windows Basic Render Driver/ANGLE are not TITAN RTX. Budget failures, adverse tails and inconclusive throughput remain unresolved in those cohorts. |
| [Web Renaissance application controls][web-controls] and [browser evidence directory][web-evidence] | #805 frozen head `995c9dd3755e42819a9c2fb4d46226bc813331a3`, Draft/HOLD. Each browser export and earlier modified-source Linux control has its own manifest. | Synchronous native ownership, inline preparation/cancellation controls, actual browser progression, source/runtime envelope validation, separate compatibility/threaded profiles and export/download receipts. | Linux controls forcing Web ownership are prerequisites, not browser rendering/storage acceptance. Browser compatibility uses one native worker; threaded exports require their own capability and platform evidence. Legacy body arrays can stay initial while modern Workbench sample/state owners progress. Browser RAF, native completion, callbacks and declared WASM identity have distinct meanings. |
| [ObjectShard research dossier](structural/README.md) | Unmerged #797 donor `eac25f8f8994ec4d2f52a35862a5ca18b6f1f275`, frozen independently of accepted main. | Native occupied-cell/moment and rectangle-packet contracts; published-generation admission; bounded erosion, fracture and lifecycle; actual accepted-Rapier structural experiments documented by RR002. | Donor behavior is application research, not an accepted-main feature claim. A successful one-edit resting result does not establish repeated mutation, loaded contacts, joints or Cargo compatibility. Fresh RR002 countercontrols are retained in the structural dossier. |
| [Pixelboats and Water dossier](hydromechanics/README.md) | Unmerged donor `59913b22bfd2bd653718c95fc203d3cb18967d03`; initial reconciliation found the branch without a corresponding PR. | Native hydromechanical response, wetness sampling, force/torque application, authored boat parameters and interactive evaluation procedures. | Current accepted Workbench, donor Pixelboats, source-matched diagnostic adapter and reduced mathematical models are separate variants. New RR002 gauge-wall and phase-continuation experiments have their own exact identities. They cannot be recast as measured performance or behavior of an integrated production boat. |

## Historical results that must not silently become current claims

### September defects and later material ownership

The September audit is valuable because its floor, contact-off and deep-bed
controls distinguish material coupling from simple rigid-body resting behavior.
It records masked-grain Wall proxy contacts and material ejection through a thin
barrier. The current REM002 contract explicitly changes those mechanisms:
masked storage no longer substitutes a Wall material in the kernel, ejection
checks the traversed path, and failed ejection preserves payload. A new candidate
should retain those regression controls. It should not be judged against a
historical defective behavior merely because that behavior once had a large
characterisation matrix. [Sources: September audit][pchar-audit],
[current coupling contract][coupling-contract].

Historical characterisation tolerances, sink envelopes and late-creep limits
were fixture-specific provisional criteria. No historical numerical threshold
in this inventory becomes an approved physical-quality threshold. Likewise,
`seed=0..4` in that apparatus is a fixture-coordinate/layout selection; describing
it as five independent stochastic engine seeds would exaggerate the evidence.
Diagnostic histogram capacities and body row limits have also changed, so a
current reducer must inspect the schema and overflow counters before treating
an older row count as complete. [Source: characterisation runbook][pchar-runbook].

### Cold Wave work, retained phase and exact shortcuts

PERF's initial warm-versus-cold discrepancy motivates a strict construction-age
dimension in the workload atlas. Comparing a newly prepared 2048² World with a
headless World warmed for hundreds of ticks can confound native algorithm cost
with the fraction of Wave chunks still active. Its later eight-channel oracle
compares physical/state/liquid projections, quantity, actor forces, render dirty
chunks and activity from construction. That is a stronger comparison than equal
end-point material counts. [Sources: interim findings][perf-interim],
[corrective qualification][perf-001c].

The exact shortcuts in PERF and the older empty-derived experiment preserve
the relevant existing activity/phase semantics. RR002's deliberately different
mask-retention protocol changes the number of Wave rounds before a common
continuation. Hydro's later intervention isolates that retained phase and its
effect on otherwise identical cell trajectories. These are compatible findings:
a proof that redundant computation can be skipped while preserving state does
not authorize omitting state-changing wake/sleep/round work. See the
[independent Wave phase review](computational/cross-review.md) and
[hydromechanical native investigation](hydromechanics/native-active-environments.md).

PERF001D explicitly supersedes the older unmatched settled actor comparison:
its fresh matched stack has nearly flat cost from zero through ten prescribed
actors in the tested native fixture. Do not retain the withdrawn “9.3 ms versus
4.7 ms” interpretation as a residual actor-mask bottleneck or add its estimated
savings to later gains. The 001D stack combines Wave v2 and epoch-clear v2;
small-world threshold and graphical polling candidates have separate runs.
Their percentages cannot be added. [Source: 001D results][perf-001d].

A later RR002 [independent source review](hydromechanics/cross-review-perf-wave.md)
identifies a moving-fixture coverage limitation: frozen `engine_bench --move-bodies`
tries to clear trailing occupancy with body ID zero, but the accepted setter
rejects zero before mutation. That path accumulates a trail rather than translating
a fixed-size mask. Its reported parity still concerns real executed work; it
does not by itself qualify vacated-cell continuation. Separate mask-relocation
and graphical application controls retain their distinct evidential value.
Correcting the fixture and asserting actual occupancy is a focused successor
experiment, not a reason to discard all external exactness results.

### Windows polling evidence and the present hosted campaign

The external Windows campaign observes published samples waiting while nominal
250 µs poll calls last 7–15 ms. Its traced L1/H2 interventions recover cadence
in the observed lapse population. The reason the OS stopped honoring the earlier
timer request is not established; an occlusion/display-power explanation remains
a hypothesis. A separate graphical 2×2 population did not contain a timer lapse,
so it cannot independently establish the same intervention effect. The later
handover explicitly retains unmeasured idle/active CPU cost and long handle-churn
coverage. [Sources: 001C][perf-001c], [later handover][perf-handover].

RR002's Linux callback-cadence control changes application callback frequency
while preserving the fixed physical timestep and all selected body/action/Wave
traces. That is evidence of an application scheduling opportunity on this host,
not a reproduction of the Windows timer-resolution mechanism. Similar rates
around 30 steps/s are insufficient to identify a shared cause. The
[callback audit](computational/callback-review.md) retains the observed inclusive
completion gaps and their attribution limits.

## Existing regression and stress assets to reuse

The following paths are present at accepted `2e8d81dd`. Their existence and
source contracts were inspected; this inventory does not claim a fresh complete
run of every suite.

| Layer or purpose | Retained assets | Reuse rule |
| --- | --- | --- |
| Native/cellular–body characterization | `tools/physics/run.py`, `analyse.py`, `verify.py`, `capture.py`; `godot/tests/test_physics_characterisation.gd`, `test_physics_async.gd`, `test_physics_instrumentation.gd` | Preserve exact fixture/reducer/schema selection, diagnostic overflow and worker/runtime identity. Extend the consumer when adding a new fixture instead of passing an unfamiliar output through a fixed historical catalogue. |
| Manual and lockstep semantics | `tools/lockstep/run_coupling_lockstep.py`, `reduce_coupling_lockstep.py`; `test_coupling_lockstep.gd`, `_desktop.gd`, `_semantics.gd` | Count acknowledged semantic work, retain physical-state bits and native hashes, and classify the first divergence. A timeout/refusal is a result, not a missing row to retry away. |
| Ordinary Workbench ownership | `test_workbench_physics_play.gd`, `test_workbench_physics_publication.gd`, `test_workbench_physics_pacing.gd`, `test_workbench_physics_causal_trace.gd`, `test_workbench_sample_idle.gd`, `test_workbench_independent_clocks.gd` | Use public Pause/Step/admission paths and current owner serials. Required diagnostic selectors remain explicit. Do not infer a native transaction from a Godot callback or an old snapshot array. |
| Physical actors and richer scenes | `test_player_acrobat_physics.gd`, `test_physical_flight_physics.gd`, `test_microscenario_stress.gd`, `pf504_stress_canvas_actual_workbench.gd` | Preserve actual body, collider and joint counts, material configuration and authoring/admission route. Articulated actor count alone is not a solver-workload descriptor. |
| Repeated reliability campaigns | `tools/ci/stress_physical_actors.py`, `stress_physical_godot.py`, `stress_rapier_same_host.py`, aggregation/reduction helpers | Keep every independent process attempt and last-phase timeout evidence, verify retained/control/patched runtime identities, and record input drift. These are useful reliability interfaces; RR002 does not duplicate the companion's deferred-BVH repair programme. |
| Pressure/Water and material coupling | `godot/tests/fixtures/lcb/lcb-physics-contracts.json`, `lcb_physics_metrics.gd`, `tools/lcb/physics_contracts.py`, Water accounting/transport tools under `tools/physics/` | Identify the actual Water bundle, source law, conserved quantity and excluded channels. Visual similarity or equal final Water total is insufficient for native trajectory or force equivalence. |

## Evidence promotion and successor use

Reuse a fixture first as a **contract and reproduction recipe**. Before comparing
its numbers, bind the new source, native and Rapier bytes, toolchain, engine,
hardware, workers, material bundle, body geometry, stepping mode, construction
age, observation level and measurement clock. Retain negative controls and
failed attempts alongside successful rows. For a newly integrated donor, first
establish that its current physical work and ownership match the intended
fixture; only then compare cost or quality.

The strongest open handoffs are consequently narrow: use WB800's phase receipts
for admission investigations, PERF's cold/settled and exact-channel controls for
native work, Netgraph's bounded observation semantics for authoring tools,
PUBPRES's pose/completion ownership for end-to-end traces, and actual Web profile
controls for portability. None selects a new physics dependency. The
[backend requirements](backend-requirements.md) and current RR002 corpus supply
the common interface for evaluating later candidates.

[pchar-runbook]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/operations/physics-characterisation.md
[pchar-audit]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-09-09-physics-characterisation.md
[coupling-contract]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/architecture/rigid-body-and-cellular-coupling.md
[rem002]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-09-24-rem002-issue11-integration-forensics.md
[profiling]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/operations/profiling-observability-and-performance.md
[lockstep]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-11-06-coupling-lockstep-feasibility.md
[stress-canvas]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-11-06-stress-canvas.md
[pubpres]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/operations/pubpres-mainline-convergence.md
[completion-clocks]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/pubpres-delivery-recovery-20261128/measurement-completion-clocks.md
[empty-derived]: https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-11-24-pubpres-playability-final/native-empty-derived.md
[perf-interim]: https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/interim-findings.md
[perf-001c]: https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/lockstep-and-wave-qualification-001C.md
[perf-001d]: https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/results-001D.md
[perf-handover]: https://github.com/techrote/cybersand/blob/ecaeb2e1c82908e1c0f368363a4b79ac1ab83b19/docs/audits/perf-engine-001-2026-11-30/handover-001D-production-candidates.md
[wb800]: https://github.com/techrote/cybersand/blob/485cb89e7e50bdddb7681abfc6b271ed430cfc84/docs/audits/wb800-admission-2026-11-30/delivery-handover.md
[netgraph]: https://github.com/techrote/cybersand/blob/16ec87059af34637e33e438fa556a6f6792d2689/docs/audits/2026-11-29-wb-ergonomics-002/decision.md
[web-controls]: https://github.com/techrote/cybersand/blob/995c9dd3755e42819a9c2fb4d46226bc813331a3/docs/audits/2026-11-30-web-renaissance-application-controls.md
[web-evidence]: https://github.com/techrote/cybersand/tree/995c9dd3755e42819a9c2fb4d46226bc813331a3/docs/audits/2026-11-30-web-renaissance
