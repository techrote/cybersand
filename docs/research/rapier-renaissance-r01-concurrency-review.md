---
title: RAPIER-RENAISSANCE-R01 independent concurrency correctness review
status: Research / Draft / HOLD
document-kind: research
scope: Deferred-BVH detached-task ownership, Rayon liveness, cooperative join semantics and upstream suitability
last-reviewed: 2026-11-30
---

# RAPIER-RENAISSANCE-R01 — independent concurrency correctness and deferred-BVH liveness review

**Disposition:** Research / Draft / HOLD. No production backend change, mainline merge, or upstream publication is authorized by this document.

**CyberSand source reviewed:** main at 2e8d81dd9510657e537e52a6e9e493e9576bf89c.

**Research evidence branch:** research/rapier-renaissance-r01-concurrency-review.

## Contents

1. Executive finding — independent verdict and confidence boundaries.
2. Live source and dependency reconciliation — exact CyberSand, Rapier, Godot Rapier, Rayon and Rust identities.
3. Source-referenced execution model — how the deferred task is spawned, queued, waited and stolen.
4. Failure mechanism classification — necessary, sufficient, demonstrated and speculative conditions.
5. Correctness review of the cooperative repair — progress argument, semantics, panic and disconnect behavior.
6. Adversarial counterexamples and reentrancy — where scheduler-wide helping is not a general liveness proof.
7. Experimental evidence — deterministic controls, progress witnesses, CPU characterization and abstract exploration.
8. Worker-count, multi-world, nested-pool and teardown analysis — operating envelope and lifecycle properties.
9. Alternative designs — structured concurrency, specific-task claiming and narrower scheduler interaction.
10. Upstream suitability — what is ready, what needs correction, and relation to Rapier PR #1096.
11. Recommended tests and questions — concrete work for RAPIER-RENAISSANCE-001/002 and upstream preparation.
12. Limitations — what this review does not prove.

## 1. Executive finding

The original deferred-BVH join is a genuine liveness defect. Its defect does not depend on proving a specific Rayon lost-wakeup race. A worker can create a detached completion-producing child in its own Rayon pool and then perform an ordinary blocking channel receive for that child. Under a schedule where no other worker executes the child, the parent consumes a worker while waiting for work whose completion itself requires pool execution. A fully saturated construction makes this dependency deadlock deterministic.

CyberSand's cooperative receive repairs that defect for the operating model actually used by the pinned Godot Rapier v0.35.2 integration. The repair changes the wait from non-cooperative blocking to repeated channel polling plus Rayon helping. When the deferred BVH job remains on the waiting worker's local deque, the next Rayon yield can execute that job directly. When another worker has stolen the job, the result can arrive through the channel. The new R01 Windows and Linux witnesses reproduce deterministic blocking deadlock at 2, 4 and 8 workers and demonstrate progress under the CyberSand helper at the same worker counts.

The historical CyberSand evidence is unusually strong for an intermittent concurrency defect: a source-matched native dump identifies a worker blocked in the deferred-BVH receive under a Rayon install; hosted controls reproduced Windows timeouts; the selected repair eliminated those timeouts in the qualified cohorts; and extensive subsequent owner use has not exposed the original hang. Those observations support the causal repair without needing to overclaim the precise sleep/wake race responsible for every historical instance.

The repair is not, however, a proof of deadlock freedom for arbitrary Rayon pools. rayon::yield_now executes one arbitrary pending job selected by the pool, not the specific deferred BVH producer. R01 demonstrates a legal adversarial shared-pool construction in which a newer local job depends on the waiting parent; the cooperative waiter executes that newer job first and becomes nested inside the dependency cycle. The same counterexample reproduces on both hosted Windows and Linux. This is an API-level robustness limitation, not a demonstrated CyberSand defect: the pinned addon uses a dedicated pool per PhysicsWorld, and source search finds Rapier's deferred-BVH producer as the relevant detached rayon::spawn in that pool.

A second qualification is CPU behavior. When the target has been stolen or is otherwise running elsewhere and yield_now reports Idle, CyberSand calls std::thread::yield_now and immediately polls again. The R01 100 ms characterization performed about 68,002 idle-yield iterations on hosted Ubuntu and 193,572 on hosted Windows. The wait is bounded by target completion in the normal case, but it is active polling rather than sleeping.

**Independent disposition:** keep the current CyberSand repair selected; do not revert it. Treat it as technically credible and contribution-worthy, but not as an unchanged general-purpose upstream proof. Before an upstream proposal is finalized, correct the scheduler explanation, add deterministic regression coverage, decide whether the idle path should block after a proven ownership transition, and explicitly document or eliminate the arbitrary-job reentrancy surface.

Principal references:

- [CyberSand cooperative patch](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch)
- [CyberSand physical BVH validation](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-10-24-physical-actor-bvh-validation.md)
- [CyberSand issue-234 repair evidence](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/docs/audits/2026-10-24-issue-234-physical-hang-repair.md)
- [Rapier #1008](https://github.com/dimforge/rapier/issues/1008)
- [Godot Rapier #640](https://github.com/appsinacup/godot-rapier-physics/issues/640)
- [Rapier #1095](https://github.com/dimforge/rapier/issues/1095)
- [Rapier PR #1096](https://github.com/dimforge/rapier/pull/1096)
- [R01 hosted witness run 46435198979](https://github.com/techrote/cybersand/actions/runs/46435198979)

## 2. Live source and dependency reconciliation

The review does not infer the active backend from package names. It follows the selected CyberSand artifacts, build lock, addon source, crate source and scheduler lock.

| Layer | Reviewed identity | R01 relevance |
|---|---|---|
| CyberSand | main 2e8d81dd9510657e537e52a6e9e493e9576bf89c | live programme base when R01 began |
| CyberSand patch | third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch | selected source modification |
| Godot Rapier addon | v0.35.2, commit 172c66f5a88bf1164c2b8cf2d775ed889edefd75 | wrapper and pool ownership model |
| Rapier crate | rapier2d 0.35.1 | deferred BVH implementation being repaired |
| Rust | 1.98.0, rustc 88d9e12ae | retained build identity and R01 CI toolchain |
| Rayon | 1.12.0 | public yield/spawn API |
| rayon-core | 1.13.0 | local deque, sleep/wake, install and teardown implementation |
| crossbeam-deque | 0.8.7 | worker deque implementation |
| crossbeam-epoch | 0.9.20 | scheduler dependency |
| crossbeam-utils | 0.8.22 | scheduler dependency |
| either | 1.17.0 | Rayon dependency |
| Selected Windows Rapier | SHA-256 b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7 | qualified cooperative artifact |
| Selected Linux Rapier | SHA-256 566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a | qualified cooperative artifact |

The build identities are retained in [rapier-bvh-build.lock.json](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/third_party/rapier-bvh-build.lock.json) and the selected runtime hashes remain referenced throughout current main tooling and provenance.

The exact addon v0.35.2 PhysicsWorld source constructs a Rayon ThreadPool per PhysicsWorld and wraps physics_pipeline.step in that pool's install. This is important: the selected CyberSand integration is not using the process-global Rayon pool and is not sharing one pool among worlds or unrelated application subsystems. [Pinned addon PhysicsWorld source](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/rapier_wrapper/physics_world.rs).

The released Godot Rapier v0.36.1, by contrast, already uses one process-wide static Rayon ThreadPool stored in OnceLock and gives every PhysicsWorld a reference to that shared pool. Its source comment says that only one space steps at a time in the intended Godot execution model. Main currently retains that design. This is a material upgrade-boundary change: R01's shared-pool, same-registry and reentrancy findings are therefore immediately relevant to RENAISSANCE-001's forward-port analysis, even though they do not indict CyberSand's selected v0.35.2 backend. [v0.36.1 PhysicsWorld source](https://github.com/appsinacup/godot-rapier-physics/blob/v0.36.1/src/rapier_wrapper/physics_world.rs).

Rapier v0.35.1 already avoids the trivial one-worker deadlock by running deferred optimization inline when current_num_threads is one. For two or more workers it creates an mpsc channel, rayon::spawns the optimization closure and stores the receiver for a later join. [Rapier v0.35.1 solve path](https://github.com/dimforge/rapier/blob/v0.35.1/src/pipeline/physics_pipeline/solve.rs) and [join path](https://github.com/dimforge/rapier/blob/v0.35.1/src/pipeline/physics_pipeline/mod.rs).

Rayon 1.12.0 / rayon-core 1.13.0 is also pinned rather than treated generically. The release source shows local spawn calling Registry::inject_or_push. If the caller is already a worker in the same registry, the job is pushed to that worker's local deque. The push calls sleep.new_internal_jobs. Critically, the source comment says this wake attempt is not guaranteed under races and that, if no new worker is awakened, the existing worker is expected eventually to pop its own job. [Exact registry source at the 1.12.0 release merge](https://github.com/rayon-rs/rayon/blob/c9ced185ae3508246a9eb70c8407a1199bb1b77f/rayon-core/src/registry.rs) and [sleep source](https://github.com/rayon-rs/rayon/blob/c9ced185ae3508246a9eb70c8407a1199bb1b77f/rayon-core/src/sleep/mod.rs).

This source fact corrects one upstream narrative. Rapier PR #1096 currently says that Rayon wakes no sleeping worker for a local push. That is too strong for rayon-core 1.13.0. Rayon does attempt to signal/wake for local pushes; the implementation explicitly documents that the attempt may fail under races and relies on the local owner eventually making progress. The original blocking receive breaks that fallback assumption.

Live upstream has independently converged on the same repair family. Rapier PR #1096, opened 2026-11-29 against current master, replaces recv with try_recv plus rayon::yield_now and cites the multi-world reproducer in #1095. As of this review it is open and mergeable, with no submitted reviews or discussion. Its four current workflow runs (Rapier CI build, C bindings, Python bindings and Bevy plugin) all completed as action_required rather than accepted green evidence. This independent convergence materially supports the repair direction but is not a substitute for correctness analysis.

The Godot Rapier #640 thread now adds an independent macOS reproduction against released v0.36.1: 8 of 30 separate default-thread-count processes hung with the same join_deferred_bvh_optimize -> recv topology, while forcing physics/rapier/solver/num_threads = 1 produced 0 of 30 hangs and identical reported transform hashes. This is not an R01-run experiment and the report has not been independently reproduced here, but it materially broadens the external evidence: the defect persists beyond the older Windows-only observations, survives the 0.36.1 addon release, and disappears when the detached parallel path is disabled.

## 3. Source-referenced execution model

### 3.1 Pinned CyberSand call topology

The selected addon creates a dedicated pool P for world W. A normal step is:

    Godot caller C
      -> W.thread_pool.install(step)
           -> Rayon worker R0 executes PhysicsPipeline::step
                -> broad phase produces deferred optimization task B
                -> rayon::spawn(B) from R0
                -> continue narrow phase / solver work
                -> join_deferred_bvh_optimize
                     -> wait for B result

Because spawn is called from R0 while R0 belongs to P, Registry::inject_or_push places B on R0's local deque. A different idle worker may steal B. The local push also invokes the sleep subsystem's new_internal_jobs signal path, which may wake a sleeping worker. Neither stealing nor successful waking is guaranteed to have happened before R0 reaches the join.

The external Godot caller C is not itself a substitute worker in this topology. ThreadPool::install arranges execution in P and waits for the installed operation to finish. The useful scheduler capacity is therefore the pool workers.

### 3.2 Original blocking wait-for graph

Let R0 be the worker executing the step and B the deferred producer:

    C waits for installed step R0
    R0 waits in mpsc::Receiver::recv for result(B)
    B needs execution by some Rayon worker in P

If B is still queued and no other worker executes it, the graph has no enabled progress edge. In the one-parent/two-worker intermittent case, the second worker may be sleeping, occupied, or simply fail to acquire B before R0 blocks. In a saturated construction every worker can be made to own one child and then block; no scheduler-specific sleep explanation is needed.

The important invariant is not a particular OS wait primitive. It is that a pool worker converts a scheduler-managed child dependency into a non-cooperative external blocking wait while the child is still scheduler-owned.

### 3.3 Rayon helping model

Rayon itself uses cooperative waits for its structured operations. WorkerThread::wait_until first takes local work, then steals, then considers injected work, and only enters the sleep protocol when there is no useful work. WorkerThread::yield_now similarly finds one job and executes it synchronously, returning Executed, or reports Idle. [Rayon WorkerThread source](https://github.com/rayon-rs/rayon/blob/c9ced185ae3508246a9eb70c8407a1199bb1b77f/rayon-core/src/registry.rs).

CyberSand's helper makes the detached mpsc join resemble that scheduler-friendly behavior:

    poll result channel
      success -> return task
      disconnected -> fail
      empty while in Rayon worker ->
          execute one pool job with yield_now
          if no pool job, yield OS time slice
          poll again
      empty outside Rayon worker ->
          preserve ordinary blocking recv

The key difference from Rayon's internal structured latches is that the mpsc dependency is opaque to Rayon. The helper manually re-enters the scheduler while the external dependency remains incomplete.

### 3.4 Work stealing and queue order

The default worker deque is locally LIFO. A worker prefers its local deque, then steals from other workers, then checks injected jobs. A thief obtains work from the opposite end of the victim deque. Local LIFO makes the freshly spawned B attractive to the owner if no newer local work has been pushed. It also creates the reentrancy caveat in section 6: a newer local job can be selected before B.

No fairness guarantee in the reviewed API establishes that an arbitrary older local job must execute within a bounded number of yields if jobs continue to be created ahead of it. Finite terminating backlogs make progress plausible; unbounded self-replenishing work does not provide a liveness proof.

### 3.5 Pool installation and nested pools

If install is invoked from a worker already in the same registry, Rayon executes the operation in that worker context rather than treating it as unrelated external work. For cross-pool installation, Rayon injects into the target registry and the caller's existing worker cooperatively waits using its original registry's wait machinery. This is better than simply parking the outer worker.

Therefore nested pools are not, by themselves, a counterexample to the repair. A hypothetical addon outer pool plus a distinct Rapier inner pool can still make progress because the inner deferred task is owned by the inner pool and the inner worker performs the cooperative join. Oversubscription and callback dependencies remain separate concerns.

## 4. Failure mechanism classification

The review deliberately separates statements that are often collapsed into one story.

| Proposition | Classification | Evidence |
|---|---|---|
| A deferred BVH task is spawned into Rayon and later joined through mpsc | Demonstrated source fact | Rapier v0.35.1 source |
| In a 2+ worker pool, the spawn from the step worker is normally local to that worker's deque | Demonstrated source fact | rayon-core Registry::inject_or_push |
| Local push attempts to notify the sleep subsystem | Demonstrated source fact | WorkerThread::push and Sleep::new_internal_jobs |
| That notification is guaranteed to wake a worker | False | rayon-core source explicitly says it is not guaranteed under races |
| Local push never wakes a sleeping worker | False / overstated | contradicted by new_internal_jobs implementation |
| Blocking recv can leave the owner unable to execute its own queued producer | Demonstrated dependency fact | source topology and deterministic R01 witness |
| All workers can be occupied by parents that each own a queued child and then block | Demonstrated sufficient deadlock construction | R01 control-all witness |
| CyberSand's historical Windows stall was inside join_deferred_bvh_optimize | Demonstrated for captured dump | source-matched issue-234 stack readback |
| Every historical timeout was caused by exactly the same scheduler race | Not demonstrated | historical audit correctly avoids this claim |
| A specific lost wakeup occurred in the captured production hang | Plausible but not demonstrated | sleeping topology plus source race allowance; no event-level wake trace |
| Cooperative yield lets a clean waiting worker execute its queued producer | Demonstrated | source semantics and R01 2/4/8 witnesses |
| Cooperative yield is deadlock-free for arbitrary jobs in an arbitrary shared pool | False | R01 reentrancy counterexample |

Necessary conditions for the original deadlock instance are narrower than the popular description. A deferred task must actually have been spawned; the result must still be unavailable when the parent reaches the join; the parent must block non-cooperatively; and no other executor may complete the producer. A sleeping peer is one way to satisfy the final condition, not a logical necessity.

A sufficient condition is stronger and deterministic: for N pool workers, run N parent jobs; each parent locally spawns a producer; synchronize all N parents after their spawn; then let all N parents perform blocking receives. Every worker is consumed by a parent while every completion-producing child is queued. The R01 apparatus executes exactly this construction for N = 2, 4 and 8.

This distinction matters upstream. The defect should be explained as an unsafe detached-child/non-cooperative-join pattern. Scheduler sleeping and missed wake opportunities explain why the bug can arise intermittently in ordinary physics execution, but the fundamental liveness problem exists independently of any alleged scheduler defect.

## 5. Correctness review of the cooperative repair

### 5.1 Progress under the current clean-pool invariant

Assume the following operating conditions, all of which match the reviewed CyberSand path:

- the waiting code executes on a worker of the same pool into which B was spawned;
- B terminates unless it panics;
- no newer arbitrary detached job on that worker has a dependency back-edge to the waiting parent;
- any other pool jobs selected by yield_now terminate;
- the pool is not externally stopped while the step is active.

Immediately after an Empty channel poll, the waiter calls yield_now. If B remains local and there is no newer local job, B is the preferred local job and executes synchronously on the waiter. Its closure runs the optimization and sends the task; the next channel poll succeeds. If B was stolen, another worker owns its execution and can send the result. If yield executes some finite independent work first, the loop returns and tries again.

The deterministic R01 all-worker witness removes spare capacity entirely and still completes under the helper: every parent worker can execute its own queued child. The stricter phase-bound version uses two barriers so no child is submitted until all parents have been admitted and no parent starts waiting until all children are queued; it passes cooperatively at N=1, 2, 4 and 8 on both platforms. A variant whose producer itself performs rayon::join also passes at all four worker counts. This is stronger liveness evidence than relying on a probabilistic wake race.

Same-pool affinity is part of that argument. R01's wrong-pool negative control shows that a waiter executing in pool B cannot rescue a producer stranded in occupied pool A merely by calling yield_now; the helper services the current Rayon registry, not an arbitrary registry.

### 5.2 Physics and data semantics

The patch does not duplicate the BVH task or change its result representation. The same receiver still yields the single task object, and broad_phase.finish_deferred_optimize is invoked after receipt as before. No physics parameter, solver mode, broad-phase algorithm, pool size or material behavior changes.

The historical paired qualification and subsequent operation provide practical evidence that the scheduler change did not alter visible simulation outcomes in the accepted workloads. R01 did not repeat the full physics equivalence corpus because that is already covered by the predecessor evidence and RENAISSANCE-001/002.

### 5.3 Outside-pool behavior

CyberSand explicitly handles rayon::yield_now returning None by falling back to the original blocking recv. This is a conservative and useful property. Outside a Rayon worker, no scheduler work can be helped by the current thread through yield_now, so polling would only burn CPU.

The R01 outside-pool witness passes on both Windows and Linux.

Rapier PR #1096 currently differs here: it treats both Idle and None as reasons to call std::thread::yield_now and continue polling. That means its helper can spin outside a Rayon worker. CyberSand's branch is preferable on this point unless upstream can establish that the join is impossible outside a pool and encode that invariant directly.

### 5.4 Disconnect and panic

CyberSand preserves the old failure message when the sender disconnects. The synthetic R01 disconnect witness catches that panic successfully on both platforms.

Rayon spawn wraps the detached closure in Registry::catch_unwind. The reviewed source states that if there is no configured panic handler, or if the panic handler itself panics, Rayon aborts the process. If a custom handler consumes the panic and returns, the sender is dropped and the waiting receiver can observe Disconnected and panic on its own stack. The pinned Godot Rapier pool is constructed without a custom panic handler, so a true panic inside B is expected to be process-fatal before channel-level recovery becomes important.

R01 now also exercises the recoverable branch directly. A one-worker pool with a custom non-aborting panic handler runs a detached producer that intentionally panics while owning the sender. On both hosted Windows and Ubuntu the handler observes the producer panic, the sender disconnects, the cooperative waiter emits the existing "the deferred BVH optimization task died" panic, and the harness catches that join-side panic. The phase-bound oracle passes on both platforms. This closes the synthetic panic/disconnect path without changing the production panic policy.

### 5.5 CPU consumption

The helper is cooperative when runnable pool work exists, but after yield_now returns Idle it performs std::thread::yield_now and retries. An OS yield does not sleep until the channel changes. The hosted R01 synthetic 100 ms delayed-sender case recorded:

| Platform | Run 46435198979 | Run 46435926296 |
|---|---:|---:|
| Ubuntu hosted runner | 68,002 | 75,647 |
| Windows hosted runner | 193,572 | 226,638 |

These numbers are environment observations, not stable performance benchmarks. They are sufficient to prove the qualitative point: the idle path can poll tens or hundreds of thousands of times over a 100 ms wait.

In actual Rapier, B is normally short and a long idle period is pathological, so this is not evidence of a present user-visible CPU regression. It is nevertheless a maintainability issue worth addressing upstream.

A promising refinement is to block on recv after yield_now reports Idle, because the target was originally local and an Idle result strongly suggests that the target is no longer available as runnable work to this worker and has been claimed elsewhere. R01 does not elevate that intuition to a proof. The precise ownership/race argument should be established against crossbeam/Rayon semantics before changing production behavior.

## 6. Adversarial counterexamples and reentrancy

The repair introduces a new execution path: while logically waiting for B, the parent may synchronously execute an arbitrary job J selected by Rayon. J executes nested on the waiting worker's stack before receive_deferred_bvh can poll the result again.

That is safe only if selected jobs do not require the suspended parent continuation.

R01 constructs the following two-worker case:

    R1: deliberately occupied

    R0 parent P:
      spawn target B
      spawn newer unrelated job U
      cooperative receive for B
        -> yield_now chooses newer local U first
             U waits for P to finish
             P cannot finish until yield_now returns
             yield_now cannot return until U finishes

This produces the dependency cycle:

    P continuation -> return from U -> P continuation

B may be perfectly healthy. It can even complete on another executor and place the result in the channel; P still cannot poll the channel while it is nested inside U.

The witness times out with the expected watchdog exit on both hosted Windows and Ubuntu using the exact pinned Rayon dependency set. Therefore the proposition “yield_now makes a detached-task join generally deadlock-free” is false.

This does not invalidate CyberSand's current repair. The pinned v0.35.2 addon creates a dedicated physics pool, and search of the relevant Rapier source finds the deferred BVH closure as the detached rayon::spawn in this path. Structured parallel operations do not normally leave dependent detached jobs behind after their own joins return. No current CyberSand evidence shows a U-style back-edge.

The counterexample is still important for upstream API design and the imminent addon upgrade boundary. Released Godot Rapier v0.36.1 already uses one static shared pool for all PhysicsWorlds. The addon's documented assumption is that only one space steps at a time; under that assumption, sharing the pool reduces surplus threads without introducing concurrent cross-world step work. If that serialization invariant can be violated by an embedding, callback path, future engine change or independent use of Rapier's pool, the set of jobs a yield may execute broadens and cross-world dependency cycles become a concrete liveness target.

Fairness creates a weaker version of the same concern. Default local scheduling is LIFO. If k newer terminating jobs are queued after B, B can be delayed behind those k jobs. The retained abstract model records producer rank k+1 under that simple LIFO abstraction. Finite k is delay, not deadlock. An unbounded stream of newer local work can become starvation.

## 7. Experimental evidence

The research apparatus is retained under research/rapier-renaissance-r01. The Rust lock reproduces the exact scheduler dependency identities from the pinned addon and CI installs Rust 1.98.0. Every expected hang occurs in a child process guarded by an independent three-second watchdog; the suite only accepts exit 124 for the declared negative controls.

Two hosted runs are retained:

- [Run 46435198979](https://github.com/techrote/cybersand/actions/runs/46435198979), source 52bb35aad92cbfe68d6535cfd1cc7a4a98d5accb: first exact-version scheduler suite and model replay.
- [Run 46435926296](https://github.com/techrote/cybersand/actions/runs/46435926296), source 00d039a5f10aa5d14f636ccf3a2f4f9628609ed4: stricter phase-bound controls plus nested scheduling, panic, cross-pool and teardown cases. Every expected timeout is accepted only after its arming markers prove that the intended dependency state was reached.

| Experiment | Ubuntu | Windows | Interpretation |
|---|---|---|---|
| generic blocking saturation, N=1/2/4/8 | phase-verified timeout | phase-verified timeout | non-cooperative parent/child dependency deadlocks without spare execution capacity |
| cooperative saturation, N=1/2/4/8 | pass | pass | helper executes completion work with no spare worker |
| cooperative producer containing rayon::join, N=1/2/4/8 | pass | pass | nested structured work inside B is not itself a counterexample |
| cooperative reentrancy / nested-ready back-edge | phase-verified timeout after PRODUCER_SENT | same | arbitrary yielded U can suspend P even when the awaited result is already ready |
| nested-finite control | pass | pass | releasing U restores P and completion |
| finite LIFO backlog, 1,000 newer jobs | pass; all 1,000 ran before B | same | finite backlog delays rather than deadlocks; no bounded fairness inferred |
| claimable-target sketch under contamination | pass | pass | specific ownership avoids arbitrary scheduler helping in the witness |
| outside-pool fallback | pass | pass | CyberSand preserves blocking semantics when yield_now returns None |
| custom panic-handler producer panic | pass | pass | producer panic -> sender disconnect -> expected join panic |
| cross-pool install | pass | pass | outer worker cooperatively helps its own pool while target-pool install runs |
| cooperative wait in wrong pool | phase-verified timeout | same | helping the wrong registry cannot make producer progress |
| pool drop with detached task outstanding | pass | pass | task remains live through registry termination accounting |
| receiver drop / failed send | pass; payload dropped once | same | no double-drop in synthetic ownership case |
| idle polling, approximately 100 ms sender delay | 68,002 then 75,647 idle yields | 193,572 then 226,638 | active polling demonstrated, not a stable performance benchmark |
| retained abstract state exploration | pass / exact JSON match | pass / exact JSON match | simplified dependency model remains reproducible |

The all-workers control is intentionally stronger than the historical intermittent reproducer. It demonstrates a sufficient deadlock schedule without requiring an OS sleep race. It is not a reproduction of the BVH computation itself; the child job is reduced to a channel send so the scheduler dependency can be isolated.

The branch also contains an independently-created finite-state exploration at commit 138278a846516edf70be8f26d91a0a615d1d685e. For N=1 through N=6 under its stated saturation abstraction, blocking policy has a dead-end state while cooperative policy reaches completion without a dead-end. The model separately preserves the nested-U dependency cycle and a simple FIFO/LIFO rank comparison. Its assumptions explicitly exclude locks, external injection, nested tasks and wake transitions. It is an argument about dependency structure, not a model check of Rayon implementation code.

Historical CyberSand evidence remains relevant and complementary. The issue-234 record identifies the blocking worker in join_deferred_bvh_optimize, notes that another Rapier worker was parked in the scheduler, and explicitly avoids claiming that this proves a particular lost wakeup. Paired Windows controls had nonzero timeouts while the cooperative cohort had none; Linux did not reproduce the intermittent baseline. The final registered qualification and later heavy use further increase practical confidence.

## 8. Worker-count, multi-world, nested-pool and teardown analysis

### 8.1 Worker-count sensitivity

Rapier v0.35.1 runs the deferred optimization inline when current_num_threads is one, so the detached-task hazard begins at two workers. Rapier #1008 reported very high reproduction at two to four workers and less consistent reproduction with larger pools. That non-monotonic incidence is unsurprising: more workers increase steal/wake opportunities as well as scheduling interleavings.

The deterministic R01 saturation construction deadlocks in the generic scheduler witness at every tested N = 1, 2, 4 and 8 because it intentionally removes spare capacity. Rapier v0.35.1 itself does not take the detached path at N=1: it runs the deferred optimization inline when current_num_threads() is one. The N=1 strict control therefore validates the generic dependency topology, not a reachable v0.35.1 production path. For N>=2, “larger pools reproduced less often” must not be interpreted as a correctness property.

### 8.2 Multiple physics worlds

Pinned Godot Rapier v0.35.2 gives each PhysicsWorld a distinct ThreadPool. A world therefore cannot normally steal or execute another world's queued BVH task. Multiple worlds can still contend for CPU and create many scheduler threads, but their queue ownership is isolated.

Rapier #1095's 16-world reproducer is consistent with this model: many independent two-worker pools create many opportunities for the same per-world race. It does not require cross-world stealing.

Released Godot Rapier v0.36.1 changes this architecture to one static shared pool, while documenting that only one space steps at a time. If that single-stepping invariant holds, worlds share capacity but do not concurrently populate the pool from independent steps. RENAISSANCE-001 should verify the invariant in the actual Godot integration rather than assume it. Any configuration that permits concurrent world steps, or other dependent jobs in the same shared pool, should carry a dedicated cross-world liveness suite rather than inheriting v0.35.2 assumptions.

### 8.3 Pool installation

The addon performs pool.install around step, so the deferred spawn is made by a registered worker of that pool. This makes the local-queue argument direct.

Rayon's cross-pool install path does not simply block an outer worker; it uses a cooperative wait while an operation executes in the target pool. The strict cross-pool witness confirms this: a one-worker pool A owns the producer, its worker enters a one-worker pool B through install, B blocks on A's channel, and A's suspended worker still services A so the producer runs and the operation returns.

The complementary wrong-pool witness times out on both operating systems. When the producer is queued in occupied pool A but receive_deferred_bvh executes as a worker of pool B, yield_now services B and cannot help A. Same-registry affinity between the waiter and the scheduler-owned producer is therefore a substantive operating assumption of the cooperative repair, not just an implementation detail.

### 8.4 Sleeping and waking

Local push calls new_internal_jobs. The source attempts to update the jobs event counter and wake capacity based on idle/sleeping counts. Its own comment explicitly warns that, under races, a local push may fail to wake a new worker and relies on the existing owner eventually popping the job.

The original Rapier recv removes that owner from scheduler participation. This is the most precise source-level way to connect the implementation to the observed sleeping-worker topology without asserting an unobserved event-level lost wakeup.

### 8.5 Teardown

Rayon detached spawn increments the registry termination count before enqueue and decrements it after the spawned closure completes. Pool destruction therefore does not intentionally discard an outstanding detached spawn. Workers remain associated with the registry until termination accounting permits shutdown.

This avoids a straightforward “pool drops while B is still queued, receiver waits forever because B vanished” failure mode. It also means a permanently stuck detached job can delay clean pool termination. In the pinned Rust ownership model PhysicsWorld cannot normally be dropped through the same mutable path while its step call is still borrowing it.

The strict teardown witness supports the source analysis: after a one-worker ThreadPool is dropped while a detached job is outstanding, releasing that job lets it finish and signal completion on both hosted platforms. A separate receiver-drop case verifies that a payload from a failed send is dropped exactly once. These are synthetic ownership/lifecycle witnesses rather than proofs of the full Rapier object graph, but no R01 evidence indicates that the cooperative repair creates a teardown use-after-free or task lifetime violation.

## 9. Alternative designs

### 9.1 Keep the CyberSand helper unchanged

This is the lowest-risk current CyberSand choice. It has strong qualification history, exact-source deterministic witnesses, conservative outside-pool behavior and no observed regression in heavy use.

Its weaknesses are active idle polling and the general arbitrary-job reentrancy surface. Those weaknesses are mostly latent under the current dedicated-pool invariant.

### 9.2 Block after a confirmed Idle yield

A narrower loop could try the channel, execute one available Rayon job, and if yield_now reports Idle switch to blocking recv instead of repeated OS yields.

This would remove the demonstrated busy-poll case after the local queue is exhausted. The argument depends on proving that once the originally-local B is no longer discoverable as runnable work by the owner, some other executor has claimed B and will either send or drop the sender. That appears plausible from the reviewed queue/steal implementation but R01 has not established it as a formal ownership theorem. Treat this as a research candidate, not an immediate patch.

### 9.3 Claimable specific target

R01 includes a proof-of-concept ownership pattern. Put the deferred task behind an exactly-once claim:

    shared slot initially owns B
    detached worker attempts to take B from slot
    joiner also attempts to take B from slot

If the joiner wins, it runs B directly and never calls scheduler-wide yield. If the slot is empty, the worker has already claimed B, so the joiner can block for that known owner to send the result.

The R01 claimable-target witness survives the same unrelated-U contamination that deadlocks the cooperative helper. This design provides a stronger local liveness story because the join point never executes arbitrary pool work.

The costs are extra synchronization, more state, panic/poison handling and a larger upstream change. A production version should use an ownership primitive with explicit poison-free semantics and test exactly-once execution under races.

### 9.4 Structured concurrency

A Rayon scope or join expresses ownership and completion dependencies more directly than detached spawn plus mpsc. Rayon structured waits already keep workers useful while waiting and have established panic propagation behavior.

The difficulty is architectural: Rapier intentionally overlaps BVH optimization with several later pipeline stages and stores the deferred result across function boundaries. A scope must remain alive across the entire overlap region, or the pipeline must be reorganized so the optimization and the independent middle work become two structured branches. This could provide the strongest long-term semantics but is not a small backport.

Structured waiting can still execute other scheduler work while joining, so structured concurrency improves lifetime/panic ownership but does not automatically eliminate every arbitrary shared-pool reentrancy question. The dependency boundaries must still be designed carefully.

### 9.5 FIFO spawn

Rayon exposes spawn_fifo. It can improve ordering among FIFO-spawned jobs, but it is not a sufficient general fix. Regular local jobs can still interact with the worker's scheduling, and FIFO ordering alone does not remove dependency back-edges. It is worth measuring as a fairness variant, not treating as a liveness proof.

### 9.6 Single-worker or inline-only execution

Running B inline is trivially safe with respect to the detached join and is already the one-worker path. Extending that policy to all worker counts would sacrifice overlap and avoid the class entirely. It is a useful diagnostic/control configuration, not the preferred performance architecture.

## 10. Upstream suitability

CyberSand's work is suitable to offer upstream as evidence and as a patch lineage, but the best contribution is now coordination with Rapier PR #1096 rather than a competing publication. The upstream PR independently implements the same central idea one day before this review and cites a fresh multi-world reproducer. R01 should therefore improve the technical record around that proposal.

The current upstream PR should not be accepted unchanged on the strength of its explanatory comment. “Rayon wakes no sleeping worker for a local push” is contradicted by rayon-core 1.13.0 source. The defensible statement is that local push attempts to notify/wake, the wake is documented as not guaranteed under races, and the owner is expected eventually to pop local work; blocking recv violates that fallback expectation.

CyberSand's outside-pool branch is also semantically cleaner than #1096's current unconditional polling loop. If upstream can prove join_deferred_bvh_optimize is always called from a Rayon worker when deferred_bvh contains a receiver, it should encode/assert that invariant. Otherwise, retaining CyberSand's blocking fallback avoids pointless polling.

Upstream regression coverage should include a deterministic no-spare-worker case rather than only a probabilistic 100-run workload. The R01 all-worker construction is deliberately generic and can be reduced into a unit test without physics cost. A two-worker “other worker occupied” test like CyberSand's current patch is also useful, but the all-worker barrier construction makes the dependency defect independent of wake timing.

An upstream-ready review should also decide whether the arbitrary-job execution contract is acceptable. If the pool is documented as internal/dedicated and Rapier has no other detached dependency back-edges, the cooperative approach is reasonable and small. If shared/custom pools are a supported embedding, a target-specific claim or structured design provides a stronger guarantee.

No external comment, PR update or publication was made by R01.

## 11. Recommended tests and technical questions

For RAPIER-RENAISSANCE-001/002 and any later upstream preparation:

1. **Preserve the deterministic saturated controls.** Keep N=2 and at least one higher N. Negative controls must remain bounded watchdog failures, not skipped or rewritten as success.
2. **Add a real Rapier deferred-BVH witness.** Force or instrument a broad-phase state that creates the optimization task, then combine it with controlled worker occupancy. The generic scheduler witness proves the pattern; a crate-level case closes the last mapping step.
3. **Instrument real helper behavior.** Count channel polls and Yield::{Executed, Idle} in a stress build to learn whether actual physics ever spends meaningful time in the idle-poll path.
4. **Test the Idle-to-block candidate.** Establish, from Rayon/crossbeam ownership semantics plus adversarial tests, whether Yield::Idle after local spawn is sufficient to block safely on the receiver.
5. **Retain and lift the panic/disconnect witness toward Rapier.** The standalone custom-handler case now passes on both platforms; add a crate-level deferred-BVH variant if Rapier wants explicit coverage of that failure contract.
6. **Qualify the released v0.36.1 shared-pool architecture.** Verify the addon's “only one space steps at a time” invariant in Godot, then deliberately violate/relax it in a synthetic harness to test cross-world dependency back-edges. Do not assume v0.35.2's dedicated-pool result transfers.
7. **Compare claimable-target and structured designs.** Measure overhead and code complexity against the current helper; evaluate exactly-once execution and teardown.
8. **Correct scheduler wording upstream.** Reference new_internal_jobs and its documented non-guaranteed wake behavior.
9. **Preserve outside-pool semantics or assert impossibility.** Avoid #1096's indefinite active polling when yield_now returns None unless the call site invariant makes None unreachable.
10. **Track upstream disposition without conflating it with proof.** Reviews and merged CI on #1096 will increase confidence but should not replace the dependency argument and deterministic controls.

Technical questions for the principal research team:

- RENAISSANCE-001 will encounter the released v0.36.1 shared static pool rather than v0.35.2's per-world pools. Does CyberSand adopt it unchanged, preserve per-world pools temporarily, or use another pool ownership policy while qualifying the upgrade?
- Can the deferred optimization be represented as a claimable task without imposing a mutex on the common join path?
- Is there a Rayon-supported primitive closer to “help until this external condition changes” that avoids active polling and arbitrary reentrancy, or should Rapier stop expressing the dependency through mpsc?
- Can the overlap region be restructured into a Rayon scope/join without expanding mutable borrows or making the pipeline harder to maintain?
- What maximum BVH optimization duration is observed in CyberSand's largest current and planned physics workloads? That bounds how material the idle-poll CPU behavior can become.
- Do multiple CyberSand World2Ds actually step concurrently in the current Godot integration? If not, a shared pool may be a performance improvement but should be qualified against R01's cross-world threat model before adoption.

## 12. Limitations

R01 does not claim a formal proof of rayon-core. The retained state exploration is deliberately abstract and excludes scheduler wake transitions, locks and arbitrary nested jobs in its independent-producer model. Its nested-job model demonstrates a dependency cycle, not an implementation-level exhaustive interleaving proof.

The deterministic Rust witness uses minimal channel-sending jobs rather than the real BroadPhaseBvh optimization task. This isolates scheduler liveness and makes the negative control deterministic, but crate-level forced-BVH regression remains desirable upstream.

R01 did not rebuild or replace the selected CyberSand Rapier binaries. That is intentional under the HOLD disposition and avoids duplicating RENAISSANCE-001's forward-port programme.

The CPU poll counts are two hosted-run observations per platform under a synthetic approximately 100 ms delayed sender. They demonstrate active polling but are not stable throughput or energy measurements.

No event-level trace of the original October scheduler wake attempt exists. The historical native dump proves the blocking site and worker topology, not which exact sleep/wake race occurred. Any narrative stronger than that remains speculative.

The shared-pool reentrancy counterexample is a real scheduler/dependency construction, but no evidence shows the pinned v0.35.2 CyberSand pool contains the adversarial unrelated job. It should influence upstream contract design and future shared-pool qualification without being misreported as a current CyberSand regression.

---

## R01 conclusion

The evidence supports a clear, bounded conclusion: CyberSand fixed a real liveness defect with a mechanism that is correct for its current dedicated-pool operating assumptions and has been extensively validated. The repair should remain in service.

The reliability narrative should be tightened from “Rayon lost a wakeup” to “Rapier performed a non-cooperative wait on a detached child whose progress depended on the same pool; Rayon local-push wake assistance is best-effort and its owner-progress fallback was defeated.” That statement is both stronger technically and better supported by source.

For upstream, the cooperative patch is a strong minimal fix, especially with CyberSand's outside-pool fallback and deterministic regressions. A target-specific ownership or structured-concurrency design could offer stronger general guarantees if Rapier wants to support arbitrary shared pools without admitting scheduler-wide reentrancy. Those alternatives deserve evaluation, but they are not grounds to withdraw the current repair.
