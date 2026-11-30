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

| Record | Research purpose |
| --- | --- |
| [Executive synthesis](executive-synthesis.md) | Integrated causal findings, application architecture assessment and decision implications |
| [Workload atlas](workload-atlas.md) / [machine-readable axes](workload-atlas.json) | Everyday, adversarial and future workload definitions; fresh hosted application measurements |
| [Methodology](methodology.md) | Evidence classes, causal controls and observation limits |
| [Exact source/runtime identities](source-identities.json) | Accepted control and separately frozen active development |
| [Application experiment protocol](application-protocol.md) | Ordinary Workbench observation, source custody and public lifecycle controls |
| [Measured application findings](application-findings.md) | Hosted portability, callback/native-worker controls, reactive entry and terrain lifecycle |
| [Longitudinal protocol](longitudinal-protocol.md) | Sustained Water operation, repeated reset, sparse observation and complete-work counters |
| [Structural dossier](structural/README.md) | ObjectShard, geometry, mutation, splitting and lifecycle |
| [Hydromechanics dossier](hydromechanics/README.md) | Native Water, supplementary Pixelboats, force integration and dynamic quality |
| [Computational dossier](computational/README.md) | Scheduling, actual worker controls, interface costs and scaling |
| [Mechanical quality framework](mechanical-quality.md) | Quantitative definitions, physical controls and repeatable owner procedures |
| [Backend requirements](backend-requirements.md) | Mandatory contracts, quality, reliability, performance and strategic capabilities |
| [Architecture hypotheses](architecture-hypotheses.md) / [register](architecture-hypotheses.json) | Evidence, counterarguments and eleven evaluation axes for consequential alternatives |
| [Successor missions](successor-missions.md) / [register](successor-missions.json) | Prioritized proven problems, promising experiments and unresolved architecture |
| [Recovered historical evidence](recovered-evidence.md) | Earlier measurements, owner records, stress tools, superseded findings and comparability limits |
| [Companion interface](companion-interface.md) | Read-only RENAISSANCE-001 findings and explicit application qualification questions |
| [Owner research instructions](../../../tools/rapier_renaissance_002/owner/README.md) | Portable Windows fixture execution and physical evaluation |
| [Evidence archive guide](evidence-index.md) / [byte manifest](evidence/archive-manifest.json) | Raw custody, failed attempts, exact hashes and reproduction routes |
| [Execution continuity](execution-continuity.md) | Executor loss, recoverable checkpoints and evidence that could not be retained |

The synthesis and registers are updated as further causal experiments finish. Substantive source and raw-evidence checkpoints are committed throughout the session. [Draft/HOLD PR #809](https://github.com/techrote/cybersand/pull/809) is the review route; no mainline merge is performed.

## Accepted runtime control

The inspected accepted control is Godot `4.7.stable.official.5b4e0cb0f`, Godot Rapier addon `v0.35.2`, with the selected Windows/Linux x86-64 cooperative deferred-BVH join repair. The underlying crate recorded by the accepted repair provenance is `rapier2d 0.35.1`; addon and crate version numbers are distinct.

The fresh [native input verification](evidence/accepted-native-input-equivalence.json) checks all 123 recorded build-input hashes for each accepted Linux and Windows manifest against the frozen source. Each executed fixture separately verifies actual binary bytes. The original native build identity remains distinct from input-equivalent application source; nothing is rebuilt or relabelled as a newer accepted runtime.

## Retained hosted research package

**Current package:** [hosted campaign 46465351951](https://github.com/techrote/cybersand/actions/runs/46465351951), research source `1f5322e865a41d1ca5da77a62586ccebf8c5e78a`, passed twelve Linux/Windows controls. Download the [Windows artifact](https://github.com/techrote/cybersand/actions/runs/46465351951/artifacts/15398824879), then extract the contained `CyberSand-RR002-Windows-Research.zip`. The inner ZIP SHA-256 is `47518fd33f8ffd7dd8ed7f8c5d511c0be511ba156e4c524096740c792ad30c03`; its [receipt](evidence/application-hosted-windows-02/package-archive-receipt.json) and manifest bind 1,559 files. This package adds terrain and reset-smoke launchers plus the bounded longitudinal fixture. See [owner instructions](../../../tools/rapier_renaissance_002/owner/README.md). It expires on 2027-02-28 under the recorded artifact retention policy.

**Earlier package, retained for provenance:**

[Hosted campaign 46444085870](https://github.com/techrote/cybersand/actions/runs/46444085870) passed its Linux application and Windows package/launcher jobs at research source `cc82db4b24fd2d15a2d49dab092c73a7583d4515`. The [Windows artifact](https://github.com/techrote/cybersand/actions/runs/46444085870/artifacts/15389863435) contains the sealed portable ZIP; its exact [archive receipt](evidence/application-hosted-windows-01/package-archive-receipt.json) binds the original package. Artifact retention expires on 2027-02-28; source and retained measurements remain reproducible repository records. This is headless hosted portability evidence, not owner Windows 11/Ryzen/TITAN RTX or interactive acceptance.

## Initial reconciliation findings

**Source inspection:** ObjectShard M4 and Pixelboats are supplementary, unmerged workload sources. Accepted-main terrain already reuses unchanged exact rectangle shapes by chunk; ObjectShard's inspected supplementary bridge reconstructs the shapes of a changed body. The research must measure what is actually present rather than assume every geometry path has the same lifecycle.

**Source inspection:** accepted-main Water/contact coupling and Pixelboats' proposed displaced-volume buoyancy are different physical models. Results from one will not be reported as measurements of the other.

**Environmental limitation:** the shared `/workspace` filesystem was full at admission. This mission uses separate temporary worktrees, preserves other active dirty checkouts, keeps compact original evidence, and publishes recoverable Git checkpoints. Hosted CPU, rendering and timing results will not be represented as owner Windows/Ryzen/NVIDIA measurements.

## Scope boundary

RENAISSANCE-001 owns the upstream change atlas, generic cross-version engine comparisons and deferred-BVH repair research. This mission owns application workload definitions and acceptance questions. It proceeds independently of the companion's completion.
