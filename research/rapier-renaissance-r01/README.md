# RAPIER-RENAISSANCE-R01 concurrency witnesses

Research-only apparatus for the independent deferred-BVH liveness review. It does not build or replace CyberSand's selected physics backend.

## Dependency identity

The lock file copies the scheduler dependency identities from appsinacup/godot-rapier-physics v0.35.2:

- rayon 1.12.0
- rayon-core 1.13.0
- crossbeam-deque 0.8.7
- crossbeam-epoch 0.9.20
- crossbeam-utils 0.8.22
- either 1.17.0

The CI job also pins Rust 1.98.0, matching CyberSand's retained Rapier build lock.

## Running

From repository root:

    cargo +1.98.0 run --locked --manifest-path research/rapier-renaissance-r01/Cargo.toml --bin scheduler_witness -- suite
    node research/rapier-renaissance-r01/model.js

The Rust suite deliberately starts each expected-deadlock control as a child process. A three-second independent watchdog exits that child with code 124. The parent treats exactly that result as the retained negative control. Healthy/repaired cases must return zero.

## Cases

| Case | Expected | Purpose |
|---|---:|---|
| control-all 2/4/8 | 124 | deterministic all-workers detached-child plus blocking-receive deadlock |
| cooperative-all 2/4/8 | 0 | same dependency topology using CyberSand's receive helper |
| cooperative-reentrancy | 124 | adversarial shared-pool counterexample: yield_now executes a newer unrelated job with a dependency back-edge |
| claimable-target | 0 | proof-of-concept stronger ownership protocol under the same contamination |
| outside-pool | 0 | CyberSand's yield_now == None fallback retains blocking receive semantics |
| disconnect | 0 | disconnected producer still causes a panic, caught by the witness |
| idle-poll | 0 | characterizes active idle-yield loop while a result is pending elsewhere |

The reentrancy case is intentionally an API-level counterexample, not evidence that CyberSand's pinned Godot Rapier embedding creates such a job. v0.35.2 uses a dedicated pool per PhysicsWorld, and source search finds the deferred BVH producer as Rapier's only detached rayon::spawn in the relevant tree.

The pre-existing model.js/model-results.json commit is retained rather than replaced. It is a deliberately simplified finite-state dependency model, useful for checking the stated wait-for relationships and assumptions; it is not a proof of Rayon.
