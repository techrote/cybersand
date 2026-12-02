---
title: RR002 backend requirements specification
status: Current
document-kind: reference
scope: Application-derived correctness, quality, reliability, performance and compatibility requirements for future backend candidates
canonical-for: [rr002-backend-requirements]
last-reviewed: 2026-11-30
related-documents: [README.md, methodology.md, workload-atlas.json, application-protocol.md]
---

# Backend requirements specification

This specification evaluates a candidate in CyberSand's actual application. It does not select a Rapier release, authorize migration or turn exploratory timing into an acceptance threshold. The primary control is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; supplementary ObjectShard and Pixelboats sources have separate identities in [source-identities.json](source-identities.json).

A requirement can be **mandatory now**, a **mechanical-quality expectation**, a **performance qualification**, a **compatibility obligation**, or a **strategic opportunity**. These classes have different evidence needs. A new capability is not mandatory merely because a future vehicle might use it.

## Mandatory correctness and ownership

| ID | Requirement | Reason and qualification method |
| --- | --- | --- |
| AUTH-01 | Native cells remain the material authority. Mechanical collision geometry and rendered pixels cannot silently overwrite material state. | Trace ordinary paint, erosion, body occupancy and material-transfer transactions. Compare exact native quantities/masks where the fixture defines an exact oracle. |
| AUTH-02 | Each mechanical entity has one authoritative pose/velocity owner. Presentation interpolation remains a consumer. | Read authoritative PhysicsServer state, then compare rendering separately. Exercise pause, reset and owner replacement. |
| AUTH-03 | Snapshot payloads stay immutable and valid through consumption. Retirement and generation changes invalidate old authority explicitly. | Existing ownership regressions plus delayed/stale snapshot and reset fixtures. An old buffer being available is not permission to reuse it. |
| TIME-01 | Public Pause and Step preserve the accepted transaction. One completed public Step performs exactly one actual manual Rapier step. | Observe the manual-step counter and acknowledged native step serial. Do not use frame count or a stale display snapshot as the oracle. |
| TIME-02 | Fixed integration time and wall-clock throughput are reported separately. | Retain requested dt, actual completed steps, native ticks and wall duration. Slow execution cannot be concealed by changing dt or dropping work. |
| TIME-03 | Responses retain session, epoch, body identity, sample properties and bounded age checks. Duplicate/stale responses are not applied twice. | Inspect and exercise the actual coupling bridge. Record sample ordinal age separately from wall age and publication delay. |
| GEO-01 | Pixel-derived geometry obeys its declared exactness or explicit approximation contract. | Independent occupied-union oracle for rectangle/contour variants; retain holes, thin structures, disconnected regions and refused cases. |
| GEO-02 | Mass, centre of mass and inertia correspond to the declared material/geometry model. | Independent cell-square moment integration, including each cell's intrinsic inertia and the parallel-axis term. Do not compare only bounding boxes or shape counts. |
| GEO-03 | Geometry mutation produces valid contacts and queries at its declared acknowledgement boundary. | Resting, moving and dense-contact edits; observe the installation and following steps, penetration, stale queries and wake policy. Immediate replacement time alone is insufficient. |
| GEO-04 | Topology changes preserve the specified momentum/velocity contract or explicitly record intended impulses. | For COM relocation, test continuity of the velocity field and distinguish that from conservation after material removal. Splitting needs a separate fragment momentum/material ledger. |
| GEO-05 | A mass/COM update preserves correct support contacts even when the occupied union and shape handles do not change. | Supplementary M4 Cargo controls expose a signed support offset of about 0.595 cell with correct boundary queries. Test both COM-shift signs, refreshed contacts and an unchanged-mass control; geometry equality alone is insufficient. |
| GEO-06 | Body/space transitions preserve actual constraints, or reconstruct them through an explicit complete contract. | A nominal PIN type survived the detached-rebuild experiment while the body fell about 48 cells. Measure anchor motion and verify limits, motors, collision exclusions and ownership; a valid RID/type receipt is not a working joint. |
| GEO-07 | A stated geometry work allowance identifies its indivisible unit and worst observed overrun. | The accepted-main chunk path can execute one expensive chunk beyond a cooperative budget. Retain per-chunk shape count, actual changed shapes and inclusive elapsed cost before promising an editing latency bound. |
| CAP-01 | Body, shape, occupied-cell, edit and packet capacities remain bounded with explicit outcomes. | Test actual admission limits and one-over-limit cases. Do not silently drop colliders, fragments or material to obtain throughput. |
| LIFE-01 | Creation, retirement, reset and teardown do not retain live authority or abandon worker ownership. | Repeated lifecycle controls; record a bounded quiescence interval and the allocation/thread trend before declaring a leak. Preserve refusal and failed-world quarantine behaviour. |
| NUM-01 | Valid bounded fixtures retain finite poses, velocities, forces and moments. | Finite-state assertions are necessary but do not establish plausible physical behaviour. Pair them with contact/constraint/energy observations. |

The current [Workbench bridge](../../../godot/scripts/workbench_physics_bridge.gd) and [simulation worker](../../../godot/scripts/simulation_worker.gd) supply the accepted transaction context. The structural and hydromechanical dossiers identify where supplementary sources add requirements.

## Mechanical quality expectations

| ID | Expected property | Appropriate evidence; threshold policy |
| --- | --- | --- |
| QUAL-01 | Stable resting contact without unexplained drift, jitter or persistent penetration | Position/angle traces after a stated settling window; paired current/candidate runs and owner inspection. No universal pixel threshold is invented. |
| QUAL-02 | Consistent apparent weight and angular response | Known force/impulse and mass/inertia controls, followed by authored actor handling. Gameplay assistance must be declared before conservation claims. |
| QUAL-03 | Predictable contact with thin, irregular and mutable geometry | Feature-size/speed/dt fixtures, impact traces and post-edit queries. A fast projectile's swept distance must be considered relative to actual geometry. |
| QUAL-04 | Bounded constraint error at the requested compliance and actuation | Actual installed joints, anchor RMS/max error, mass-ratio and dt controls. A fixture with no valid joint is a failed apparatus, not a solver benchmark. |
| QUAL-05 | Coherent buoyancy and angular forces under equivalent physical geometry | Same occupied-union/mass properties across decompositions; translation/reflection controls; analytical submerged area where applicable. |
| QUAL-06 | Physically interpretable treatment of surrounding fluid boundaries | Distinguish wet, dry, obstructed and unknown observations. Test real barriers and cavities as counterexamples to any proposed sampling fix. |
| QUAL-07 | Understandable interaction during editing and manipulation | Public paused edit/Step and interactive owner procedure with acknowledgement, contact and response observations. |
| QUAL-08 | Deliberate damping and energy behaviour | Account for gravity, friction, actuators, drag, material loss and imposed boundary work. An open reactive world is not a closed Hamiltonian system. |

These are expectations for investigation and owner acceptance, not claims that every current path already meets them. Equivalent collider decomposition is especially consequential: a representation optimization that changes buoyancy or torque has changed mechanics even when the collision union is identical.

## Reliability requirements

The selected cooperative deferred-BVH repair remains the accepted reference. This mission does not requalify or redesign that repair; RENAISSANCE-001 owns the upstream reliability investigation.

A candidate must retain bounded completion, worker teardown, correct space/body/shape ownership and explicit failure containment under the workload corpus. Relevant stress includes repeated local mutation, burst fragments, multiple live spaces where actually required, Water boundaries, pauses, resets and long-running sessions. A single successful short scene is insufficient.

Report process timeouts, native refusals, capacity exhaustion, failed imports, interrupted execution and apparatus errors separately. An apparatus error must not be promoted into a backend defect; an environment interruption must not be relabelled as a completed experiment.

## Performance qualification

| ID | Required comparison | Interpretation boundary |
| --- | --- | --- |
| PERF-01 | Whole-application completed work and response latency on the same fixture | A faster isolated step does not imply faster Workbench execution. |
| PERF-02 | Inclusive wrapper step, API transfer, geometry mutation, native work and rendering separately | Separate render callback/upload CPU work from unavailable GPU completion. Uninstrumented solver-only time remains unknown. Do not subtract unrelated medians to manufacture it. |
| PERF-03 | Geometry installation plus an explicit post-mutation observation window and actual settling outcome | Deferring work can move cost into later steps. Report both immediate and combined transition costs; eight subsequent steps do not by themselves establish settling. |
| PERF-04 | Worker/pacing alternatives with actual controls and hardware identities | Accepted addon worker control is not assumed to match newer addons. Count runnable overlap rather than simply adding configured threads. |
| PERF-05 | Actual admitted bodies, shapes, constraints, material activity and completed steps | Record reported body sleeping flags separately from wrapper active-batch membership. A variant that performs less work needs an explicit semantic justification. |
| PERF-06 | Instrumentation-on/off and rendered/headless controls | Observer overhead and headless pacing can change conclusions. |
| PERF-07 | Repeated or alternating runs near a suspected scaling knee | Retain per-run distributions, tails and negative results. Shared-host timing is not owner-machine capacity. |

A 60 Hz request corresponds to a 16.67 ms nominal interval; that arithmetic is a scheduling budget, not an invented acceptance gate. Owner hardware, scene complexity, input latency and desired physical quality determine practical targets. Any proposed threshold should state its source, workload, confidence and tradeoff.

## Compatibility, authored Workbench Save and live Rapier/native state

The current desktop reference is Godot 4.7 with the selected native and Rapier extension interfaces on Windows/Linux x86-64. A candidate must preserve required RID lifecycle, shape APIs, joint semantics, query behaviour, force/impulse conventions, callback ownership and thread restrictions. Numeric units and coordinate conventions must be explicit, especially for angular quantities, COM offsets and fluid density.

Web is a separate platform qualification question. Its active restoration branch and backend/runtime identities must be reconciled independently. Desktop results do not establish Web concurrency, extension or performance compatibility.

Current Workbench Save preserves an authored start. It is not a complete serialized live rigid-body/cellular checkpoint or a deterministic replay system. A migration must keep existing authored files meaningful. Full mechanical state persistence, cross-version replay and long-lived mechanical worlds require explicit future schemas and ownership decisions; they cannot be claimed by successfully reopening an authored recipe.

The new ordinary reset observations record unchanged Water quantity and retained unselected body state while the native World generation changes and Wave rounds restart at zero. Separately, the [controlled phase experiment](hydromechanics/continuation-phase-findings.md) shows that executed Wave round phase can affect a later identical material event. A live checkpoint therefore needs an explicit inventory of future-relevant native, mechanical, controller and coupling state; retaining visible cells and body transforms is not enough to claim continuation equivalence.

The requirements for deterministic execution should distinguish: deterministic admission/order; exactly controlled manual stepping; repeatability within a pinned runtime/platform; and cross-runtime bitwise equality. These are different promises. Backend replacement must preserve existing exact contracts and negotiate any new numerical tolerances rather than silently claiming all four.

## Strategic opportunities

Potentially valuable capabilities include batched body state transfer, bounded mutation batches, geometry-specific collider representations, explicit resource allocation, improved mechanical telemetry, stable compliance/motors, and future hybrid rigid/deformable representations. They remain opportunities until an application workload demonstrates the need and a qualification plan accounts for correctness, ownership, persistence, authoring, portability and maintenance.

A useful backend comparison should first satisfy mandatory contracts, then compare mechanical quality and whole-application cost on the same evidence corpus. No release version is preferred in advance.
