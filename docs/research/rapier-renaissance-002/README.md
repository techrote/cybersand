---
title: RAPIER-RENAISSANCE-002 applied physics research index
status: Current
document-kind: reference
scope: Isolated Draft/HOLD research into CyberSand mechanical requirements, workloads and computational architecture; no production qualification
canonical-for: [rapier-renaissance-002-research]
last-reviewed: 2026-11-30
related-documents: [methodology.md, source-identities.json, ../../decisions/ADR-009-rapier-2d-rigid-body-backend.md]
---

# RAPIER-RENAISSANCE-002 — applied physics research

**Draft/HOLD. Research in progress.** This branch investigates what CyberSand needs from its mechanical backend. It changes no selected dependency, accepted runtime, production solver, authority contract or mainline behavior.

## Research ownership

| Investigator | Owned work |
| --- | --- |
| Principal investigator | Live reconciliation, workload atlas, application experiments, requirements, mechanical quality and synthesis |
| Structural investigator | ObjectShard, pixel geometry, mutation, fragmentation and structural quality |
| Hydromechanics investigator | Water, Pixelboats, force models, temporal coupling and active environments |
| Computational investigator | Application execution, native workers, Rapier interface costs and workload scaling |

The primary application control is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. [Exact source/runtime identities](source-identities.json) separately identify unmerged ObjectShard, Pixelboats, performance, telemetry and Web work. A PR's existence, body or local checkout is not evidence that its source has landed.

## Navigation

- [Methodology and common evidence contract](methodology.md)
- [Frozen programme and runtime identities](source-identities.json)

The workload atlas, research apparatus, specialist dossiers, result archive, backend requirements, architecture hypotheses and owner research instructions are being assembled here. Each substantive checkpoint is committed on the isolated research branch.

## Accepted runtime control

The inspected accepted control is Godot `4.7.stable.official.5b4e0cb0f`, Godot Rapier addon `v0.35.2`, with the selected Windows/Linux x86-64 cooperative deferred-BVH join repair. The underlying crate recorded by the accepted repair provenance is `rapier2d 0.35.1`; addon and crate version numbers are distinct.

For the initial Linux control, the native library's 123 recorded build-input hashes all match the accepted-main source. Both native and Rapier libraries were materialized from existing content-addressed objects and independently SHA-256 checked. They were not rebuilt or relabelled.

## Initial reconciliation findings

**Source inspection:** ObjectShard M4 and Pixelboats are supplementary, unmerged workload sources. Accepted-main terrain already reuses unchanged exact rectangle shapes by chunk; ObjectShard's inspected supplementary bridge reconstructs the shapes of a changed body. The research must measure what is actually present rather than assume every geometry path has the same lifecycle.

**Source inspection:** accepted-main Water/contact coupling and Pixelboats' proposed displaced-volume buoyancy are different physical models. Results from one will not be reported as measurements of the other.

**Environmental limitation:** the shared `/workspace` filesystem was full at admission. This mission uses separate temporary worktrees, preserves other active dirty checkouts, keeps compact original evidence, and publishes recoverable Git checkpoints. Hosted CPU, rendering and timing results will not be represented as owner Windows/Ryzen/NVIDIA measurements.

## Scope boundary

RENAISSANCE-001 owns the upstream change atlas, generic cross-version engine comparisons and deferred-BVH repair research. This mission owns application workload definitions and acceptance questions. It proceeds independently of the companion's completion.
