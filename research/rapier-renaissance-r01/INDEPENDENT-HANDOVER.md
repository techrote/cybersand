# R01 independent cross-check and handover

Disposition: research / Draft / HOLD. No selected backend change.

This addendum accompanies the full review at docs/research/rapier-renaissance-r01-concurrency-review.md. The branch advanced concurrently during investigation; the report and policy-compliant workflow already present at 3fb8604edd9011c91c8faab73725335a8298faf0 are preserved. This commit adds independent readback receipts and a local toy executor, without changing the test implementation or workflow.

## Evidence boundaries

- strict-log-readback.json contains all 40 exact parsed per-case records from the two hosted jobs of run 46435926296, source 00d039a5f10aa5d14f636ccf3a2f4f9628609ed4. Both jobs have 14 completed cases and 6 expected, phase-verified timeouts. Every oracle matched. This is log readback, not independent artifact ZIP verification.
- threaded_model.py and threaded-results.json preserve the local real-thread toy experiment (Python 3.13.5, Linux x86-64); all four expected outcomes observed. Reproduce with python threaded_model.py. It is not an implementation of Rayon or a Rust memory-model proof.
- The earlier generic hosted harness and review were added while this investigation was active. Their results were inspected independently; the strengthened external-timeout witnesses and abstract model are complementary. Do not conflate this run with a full Rapier or Godot build.
- Local Rust execution was unavailable: no Rust compiler and dependency DNS resolution unavailable. Exact-version Rust tests therefore ran on hosted Windows and Linux. Neither macOS nor Web was tested in this investigation.
- The historical selected desktop artifacts and post-merge physical campaigns are supporting evidence, not new R01 tests.

## Additional source-level qualifications

Rapier's deferred task is not necessarily a simple, indivisible producer. Its optimization path calls Parry's incremental optimizer and parallel refit. Parry 0.30.2 source at 1be4b1a7cd0a090bd7efb1207b7bc0d453f4132e, src/partitioning/bvh/bvh_refit.rs lines 221–403, uses structured Rayon joins for larger BVHs (leaf threshold 2048, maximum split depth six). The R01 nested-producer witnesses model this scheduling feature, not the actual refit algorithm.

The staged solver in Rapier 0.35.1, src/dynamics/solver/staged_island_solver/init.rs lines 461–532, uses in_place_scope with inline worker zero and scoped workers. Its scope completes before the later pipeline join. This bounds one source of potential same-step unrelated work, but does not establish a complete scheduler inventory for a shared pool.

Do not turn the Idle-to-block idea into a production recommendation based only on observing Idle or on proving that the target has been stolen. An already-running owner may itself require additional scheduled work (Parry's nested joins), and a registry snapshot is not an unconditional completion guarantee. The same caution applies to a claimable-target alternative: the pending-target self-claim case is demonstrated, but the running-target case must have a separate liveness argument. Any optimization must preserve help while necessary and prove the relevant progress conditions, including worker occupancy and cross-pool dependencies.

The addon uses an unsafe singleton (v0.35.2 src/servers/rapier_physics_singleton.rs lines 31–49). Rust's ordinary exclusive borrow rules are useful for the safe pipeline but do not constitute a proof of FFI, callback, TLS or reentrant application-lock safety. No such violation has been demonstrated in CyberSand; these are explicit upgrade review obligations.

The proposed upstream #1096 patch at 62ab369ee55a299ac199104beebba9831949e0ef is open. Its description correctly says Rayon does not always wake a peer; its inline source comment incorrectly says Rayon wakes no sleeping worker for a local push. Distinguish these statements. Reported tests are upstream author claims. Its four current GitHub Actions workflows are action_required, not green qualification evidence. No upstream write was made.

Godot Rapier #640 now contains a separate macOS v0.36.1 report: 8/30 default-thread-count processes hung in the same deferred-BVH receive topology, versus 0/30 with num_threads=1; the reporter states transform hashes were identical. Treat this as external corroboration, not R01-owned qualification. It strengthens the conclusion that the defect is cross-platform and still present in the released 0.36.1 line while leaving the repair-correctness analysis unchanged.

## Priorities for RENAISSANCE-001 and -002

1. Preserve existing backend and use minimal cooperative join as a controlled forward-port, with original receive and inline-at-join controls.
2. Independently validate new addon v0.36.1 shared pool (OnceLock in physics_world.rs lines 188–270), serialization of World2D stepping, and actual task inventory/locks.
3. Force real BVH task creation on both sides of Parry's parallel threshold, nested joins, CCD substeps and teardown; record exact producer lifecycle/pool identity/worker identity, not just wall-clock hangs.
4. Compare actual physics state, pair/event ordering and deterministic snapshots against an inline-at-the-original-join oracle. Preserve overlap timing separately; moving the optimization earlier may change semantics.
5. Instrument join latency distributions, CPU time and idle poll counts across normal and oversubscribed owner workloads. No hard fairness, CPU utilization or numerical determinism claim follows from R01's generic tests.
6. Establish producer panic, cancellation/drop, and pool replacement contracts before proposing a more invasive design. Scope/join improve lifetime/error propagation but are not a general cure for arbitrary dependency cycles.

The technically defensible finding remains: the blocking wait violates the submitting-worker progress assumption; the cooperative repair restores progress for finite independent tasks in the intended pool, but scheduler-wide arbitrary helping is not a universal liveness guarantee. Retain HOLD pending principal-team integration and owner authorization for any external contribution.
