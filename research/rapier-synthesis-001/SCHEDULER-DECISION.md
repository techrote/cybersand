# RAPIER-RENAISSANCE-SYNTHESIS-001 — scheduler decision and evidence

**Disposition: Draft/HOLD.** This lane supports the principal architecture decision: **main-thread command/lifecycle/step authority, the selected repaired Godot Rapier backend, and separate Rapier/native worker pools.** It also implements and executes the strongest alternative left by R01: target-specific claiming with a real non-scheduling Parry BVH kernel.

## What the previous evidence established

[R01 at 36676c874780](https://github.com/techrote/cybersand/tree/36676c8747808c64746dc234f3754534adb296fd/research/rapier-renaissance-r01) contains scheduler apparatus, not a production backend change. Its ownership continuation is more decisive than the original PR summary: structured join/scope can execute a younger unrelated job that waits on the joining parent's continuation; unique task ownership still stalls if an already-running producer enters nested scheduling with that dependency. These are deterministic, phase-verified counterexamples, distinct from the historical intermittent deferred-BVH hang. No particular lost-wakeup mechanism is proved.

The selected addon v0.35.2 constructs per-space Rayon pools. Released v0.36.1 changes to a first-use static pool and documents serial space stepping; it also exposes cached thread-count controls. Its unsynchronized singleton and sequential server stepping do not authorize calls from an arbitrary new application thread. The detailed source anchors and original hosted receipts remain in [R01's ownership review](https://github.com/techrote/cybersand/blob/36676c8747808c64746dc234f3754534adb296fd/research/rapier-renaissance-r01/OWNERSHIP-AND-SHARED-POOL-REVIEW.md).

CyberSand's [accepted native pool](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/persistent_worker_pool.hpp) is an exclusive-owner phase dispatcher. Overlapping or reentrant dispatch throws before replacing borrowed context. Its actual-task mode already claims only the current dispatch under the mutex and makes context retirement share that completion edge. It is not a general Rayon-compatible queue. Combining these executors would require a new scheduling and FFI ownership design, with no demonstrated whole-application gain in this mission. The [applied computational dossier](https://github.com/techrote/cybersand/blob/9412623a92bf42e7130721d0a030b2a21379befb/docs/research/rapier-renaissance-002/computational/README.md) independently places PhysicsServer RIDs and manual stepping on main, while native workers own cells and never call Godot.

## What was implemented and executed

The [Rust prototype](scheduler/src/main.rs) owns a target by `(world, generation, target)` and transfers its payload at most once under a short mutex. Computation and waiting occur after that mutex is released. A pending joiner can take only the named target; a worker that already claimed the target completes a finite serial kernel without borrowing caller state or invoking Rayon. A cancelled pending target never executes. An already-running target finishes, then its result is discarded if the generation was retired. Wrong identities cannot consume the slot. Failure discards the damaged candidate rather than claiming a rollback of lost physics state.

The real kernel is `Bvh::optimize_incremental` followed by `Bvh::refit_without_resolve`. This preserves the same change-detection flags as the parallel counterpart. Source inspection follows local binned reconstruction and sequential refit recursion; it does not infer non-scheduling behavior merely from the top-level function name. Actual scheduler contamination tests then verify that an unrelated queued dependency is not entered before this kernel finishes.

The qualification uses Parry 0.30.2 through Rapier 0.35.1 and Parry 0.31.1 through Rapier 0.36.1. The backend libraries are laboratory dependencies, not replacement Godot addons, and no Rapier pipeline stepping is claimed by this kernel test. Exact Cargo locks identify the complete dependency graphs. The Parry crate archives report `dirty: true` in their VCS metadata, so the archive checksums and extracted source hashes are authoritative; the bare upstream commit is insufficient. Baseline refit and optimizer file Git hashes independently match the R01-cited upstream commit.

The [unchanged R01 controls](r01-controls/) copy four files byte-for-byte from PR #812. Their original Rayon/Crossbeam lock remains intact. The BVH laboratory lock is derived from PR #808's exact core laboratory and retains its later Crossbeam patch versions; these graphs are deliberately identified separately.

## Source-bound results

The final local Linux campaign uses Rust 1.98.0 and the final prototype/runner input hashes retained in [adjudication](results/linux-adjudication.json), [baseline raw results](results/linux-baseline.json), and [modern raw results](results/linux-modern.json). Local results bind the accepted Git revision plus explicit file hashes for the uncommitted mission delta. Fresh hosted qualification binds the later committed candidate separately.

| Test family, per backend graph | Executed outcome |
|---|---|
| 36 serial/parallel BVH cases: 0, 1, 32, 64, 512, 2,048, 2,049, 8,192, 32,768 leaves; 1/2/4/6 workers | PASS; 12 mutations/optimizations per case; complete same-version Debug-state equality and every leaf AABB checked against independent input |
| 9 comparisons across worker counts | PASS; each size's full sequence of state hashes agrees across all four worker counts |
| 8 forced pending-target cases, 512/8,192 leaves | PASS; joiner claims exactly once while spare workers are occupied and a younger dependent job is queued |
| 2 forced running-target cases, 512/8,192 leaves | PASS; worker claims first, serial kernel completes while parent waits, unrelated dependency is acknowledged after parent release |
| 2 forced-winner result comparisons | PASS; joiner/worker outcomes produce the same tree hash |
| 2 identity/cancellation cases | PASS; wrong world/generation/target refused; pending cancellation executes zero times; old running result cannot restore into replacement generation |
| 2 failure/drop cases | PASS; injected owner failure leaves no claimable payload; a dropped receiver destroys its result exactly once |
| 3 serial logical-world routing cases | PASS; 16 worlds × 16 generations per case at 1/2/6 workers; these are owned Parry trees, not Godot World2Ds |
| 19 unchanged R01 cases | PASS for all oracles, including four expected, phase-verified subprocess timeouts |

The four retained negative cases are `join-dependent`, `scope-dependent`, `claimed-running-dependent`, and `concurrent-install-blocking`. Each preserves its exact expected phase markers before a five-second watchdog termination. They are not counted as successful production completions. R01's clean joins, both claim orders, contention, serial-world routing, outside-pool fallback, completion-versus-quiescence and first-use configuration controls also retain their original oracles.

The target-specific claim hypothesis is therefore **supported for the real bounded serial BVH kernel**. The claim by itself remains insufficient for a producer that schedules children. Nor does this demonstrate admission fairness for an arbitrary shared registry: a target join cannot rescue a caller that never reaches admission because every registry worker is blocked on its continuation.

Result publication and receipt acknowledgement are not complete Rayon wrapper quiescence. An initial prototype receipt label was corrected before these final records to say target-kernel completion and dependent-release acknowledgement. The original R01 counterexample to the stronger quiescence claim is retained.

## Measured kernel cost and its limit

The following are descriptive median milliseconds for twelve kernel calls in each four-worker case. They include optimization/refit work and allocations within those methods, exclude initial construction/mutation/installation/readback/comparison, and run serial before parallel. Other mission work shared this Linux host; this is not an owner-PC, randomized throughput, tail-latency or whole-application benchmark.

| Leaves | Parry 0.30.2 serial ms | Parry 0.30.2 parallel ms | Parry 0.31.1 serial ms | Parry 0.31.1 parallel ms |
|---:|---:|---:|---:|---:|
| 32 | 0.0024 | 0.0023 | 0.0023 | 0.0021 |
| 64 | 0.0048 | 0.0042 | 0.0037 | 0.0030 |
| 512 | 0.0161 | 0.0137 | 0.0158 | 0.0133 |
| 2048 | 0.0430 | 0.0423 | 0.0561 | 0.0535 |
| 8192 | 0.4488 | 0.2993 | 0.1875 | 0.3403 |
| 32768 | 1.9461 | 0.9135 | 0.6621 | 0.5914 |

Below the 2,048-leaf threshold, the parallel refit already takes the sequential path. Larger-tree results retain both strategies' costs and all raw samples. The evidence is sufficient to reject an assumption that serial refit is automatically impractical, but does not justify replacing the accepted helper or advertise an application speedup. Full Rapier state, event-order and CCD boundary equivalence are not implied by equality of an isolated BVH.

## Production disposition and executable boundary

Use the principal owner-session prototype with the selected Godot Rapier v0.35.2/cooperative desktop repair. Keep live RIDs, scene-node lifecycle and manual stepping on main. Producers submit copied commands at the owner boundary; world/generation and sequence fencing decides admission and publication. Native jobs remain on their existing exclusive dispatcher. Count resident threads, active work and waiting separately; two pools do not imply that all configured threads are simultaneously busy.

The target-claim/serial-kernel prototype is a completed alternative evaluation in this synthesis, not a new open-ended research programme and not a requirement to upgrade Rapier. Installing it would replace an already-qualified helper and require source-built addon, logical join-point and full-pipeline qualification. Those costs have no demonstrated application benefit here, so it loses production selection. Structured scheduling alone loses because the retained negative controls falsify its proposed isolation guarantee. An extra application physics thread loses because it would cross the current Godot singleton/scene ownership contract without a demonstrated gain.

For a future narrowly justified backend change, preserve the original logical tree-use boundaries, use no Godot callbacks, caller-dependent waits or nested scheduler work inside a claimable serial kernel, and treat cancellation as pending discard or running-result retirement. Do not resume a pipeline after losing its extracted tree. This is a concrete implementation contract, not authorization to start another general investigation.

Reproduce on Linux or Windows with active Rust 1.98.0 and Python 3.11 or newer:

```text
python tools/rapier_synthesis/run_scheduler.py --backend baseline --output results/scheduler-baseline.json
python tools/rapier_synthesis/run_scheduler.py --backend modern --output results/scheduler-modern.json
```

Run the two commands sequentially if sharing a target directory. The runner verifies child backend identity, hashes source and executable inputs, preserves partial results, and fails on any positive-case error, missing marker or incorrectly observed negative control. The owner-thread application's correctness, teardown, reconstruction, performance and physical Windows acceptance remain separate evidence, not claims made by this scheduler fixture.
