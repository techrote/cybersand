# RAPIER-RENAISSANCE-R01 concurrency witnesses

Research-only apparatus for the independent deferred-BVH liveness review. It does not build or replace CyberSand's selected physics backend.

## Dependency identity

The lock file reproduces the scheduler dependency identities from appsinacup/godot-rapier-physics v0.35.2:

- rayon 1.12.0
- rayon-core 1.13.0
- crossbeam-deque 0.8.7
- crossbeam-epoch 0.9.20
- crossbeam-utils 0.8.22
- either 1.17.0

CI pins Rust 1.98.0, matching CyberSand's retained Rapier build lock.

## Running

From repository root:

    cargo +1.98.0 run --locked --manifest-path research/rapier-renaissance-r01/Cargo.toml --bin scheduler_witness -- suite
    cargo +1.98.0 build --release --locked --manifest-path research/rapier-renaissance-r01/Cargo.toml --bin strict_witness
    python research/rapier-renaissance-r01/strict_run.py --output r01-strict-results.json
    node research/rapier-renaissance-r01/model.js

The first Rust suite uses three-second child-process watchdogs. The stricter runner uses an external five-second timeout and requires exact phase markers before it will accept a timeout as an expected negative control.

## Principal cases

| Case | Expected | Purpose |
|---|---:|---|
| blocking saturation N=1/2/4/8 | timeout | deterministic detached-child plus blocking-receive dependency deadlock |
| cooperative saturation N=1/2/4/8 | pass | same topology using CyberSand's receive helper |
| cooperative nested producer N=1/2/4/8 | pass | target may itself use structured Rayon work |
| cooperative reentrancy / nested-ready | timeout | arbitrary yielded job has a dependency back-edge to suspended parent |
| nested-finite | pass | finite nested dependency is released and parent resumes |
| finite-lifo 1000 | pass | demonstrates finite LIFO delay without inferring bounded fairness |
| claimable-target | pass | stronger target-specific ownership sketch under contamination |
| outside-pool | pass | CyberSand's yield_now == None fallback preserves blocking receive semantics |
| panic-handled | pass | custom panic handler -> sender disconnect -> expected join panic |
| cross-pool | pass | cross-pool install lets the outer worker keep helping its own registry |
| wrong-pool | timeout | yield_now cannot rescue a producer owned by another occupied registry |
| teardown | pass | detached job remains live through ThreadPool drop |
| receiver-drop | pass | failed send drops payload exactly once |
| idle-poll | pass + count | characterizes active idle-yield loop |
| model.js | pass | simplified dependency-state exploration, not a proof of Rayon |

Rapier v0.35.1 itself executes deferred BVH optimization inline at a one-worker pool, so the generic N=1 blocking timeout is a scheduler-topology control rather than a reachable v0.35.1 production path.

The reentrancy and wrong-pool cases are API-level counterexamples, not evidence that CyberSand's pinned v0.35.2 embedding exhibits those states. v0.35.2 uses one dedicated pool per PhysicsWorld. Released Godot Rapier v0.36.1 changes to one shared static pool, making these cases relevant to upgrade qualification.

Permanent hosted-run summaries are in hosted-results-2026-11-30.json. The independently-created model.js/model-results.json pair is retained unchanged and revalidated in CI.
