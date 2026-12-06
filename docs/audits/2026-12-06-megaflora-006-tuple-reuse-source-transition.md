# Reviewed Megaflora 006 source transition — tuple reuse and publication elision

6 December 2026 UTC. Mission MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006. **Draft/HOLD**. This is a source identity registration for an already-committed implementation, not performance or production admission.

Protected predecessor: 867b31fcb3bee9a7b092e74641e30053fe1bb27a. Previous registered 004 source: abdc119f935d2a0f36bbd5cb9b28710cada12366. Original #945 implementation commit: a1aa5f6902ca32bbad5215862ee0f1a7a9681449. Selected baseline: 5e8e6b2f80a40c41bad7323a9f3a13754389f167. Frozen 007 source: 023fd847a904a1e05d549acd3de6c7178445145a.

## Exact protected transitions

- MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006 / native/src/world.cpp / from_lf_sha256 360505adfb17e2c665076008872df7770befae647fddf9c382ae070206a3cb8a / to_lf_sha256 c3db5f26d2b31a36a2da1993d33b415f94bd061e998616d98118f4a62608a49e / source_commit a1aa5f6902ca32bbad5215862ee0f1a7a9681449
- MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006 / native/src/world_megaflora.inc / from_lf_sha256 e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12 / to_lf_sha256 925d55b62c488091fb0828e03da6e770b7e3758b813525e8116e065c06b9a5de / source_commit a1aa5f6902ca32bbad5215862ee0f1a7a9681449

Each current protected blob was authenticated against the original source commit, with unchanged native implementation at the selected #945 baseline and frozen 007 candidate. These two paths are the *entire* newly registered mission scope.

## Technical boundary

world.cpp conservatively skips re-publication preparation for already-published botanical certificate storage, while keeping the same coordinator dirty-box merge, invalidation, ownership, source caching and fallbacks.

world_megaflora.inc reuses an immutable radius-one planner read only before any attempted mutation; after attempted writes and aquatic transport, it falls back to existing literal reads. The native material identities, eight-byte Cell, 198 slots, water authority, finite nutrient ledger, growth and cut laws, worker ownership and scheduler are unaffected.

This registration does not substitute for exact trajectory, worker parity, independent source-matched timing, Windows runtime, graphical Workbench, or portable consumer execution.

## Historical and admission preservation

The original fixed-time global-rest tick-8192 experiment remains historical **FAIL**, superseded only prospectively. The B1/B2 unselected results, existing adverse botanical and ordinary cohorts, 95% ordinary median retention and 1.10 ordinary p99 ceiling remain enforceable. PR #945 remains Draft/HOLD; no Ready promotion, material identity transition, runtime publication, automatic merge or physical owner acceptance.

The fail-closed botanical source-admission chain continues to require pinned ancestor commit, retained audit facts and exact byte hashes for every admitted file; all further unregistered source edits are refused.
