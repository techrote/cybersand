---
title: Cumulative runtime lifecycle qualification and handover
document-kind: audit
status: Current
scope: Proposed common lifecycle contract, gates and cross-programme handover
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [README.md, ../../architecture/data-ownership-and-lifetimes.md]
---

# Contract and qualification handover (proposed, not implementation claims)

## Priority

P1 reproduced: post-summary Windows AV #788/#853; common stack, unresolved object/release authority. P1 separate: #863 compiler descendant retirement. P2: independent receipt readback implemented; runtime instrumentation and complete lifecycle corpus NOT RUN. No newly demonstrated P0 root cause. Do not declare #853 mitigated based on equal observed failure rates.

## Ownership invariants to verify

| Resource | Owner / dependency | Required retirement witness |
|---|---|---|
| MainLoop/application | SceneTree, bounded application generation | Stop admission; disconnect callbacks, finish pending work before freeing scene |
| Native World and chunk/cache storage | exclusive native owner/worker; captures detached | Stop publication, join all in-flight operations, release World after dependents; cache must not retain old generation |
| Prepared World | private preparation owner until one-use commit | Candidate cancel/fail releases its own resources; prior owner remains valid |
| Rapier World2D, bodies/shapes/colliders/joints | selected main-thread mechanical session, dependent space and leases | Retain exact World2D until acknowledged final dependent release; refusal quarantines |
| ObjectShard | coherent-body owner tied to native generation | Acknowledge material transfer/occupancy retirement before releasing dependent World |
| Vehicle assemblies and weather | per-session generation, mechanical authority borrowed | Revoke actuator/control leases, retire joints/children, preserve detached cargo/material accounting |
| Diagnostics and captures | detached scalar/value records, bounded queue | No ownership extension through observer closures or stale deferred callbacks |

This is a proposed contract, not a complete source audit. Preserve the existing canonical ownership document. State transitions UNINITIALIZED → PREPARING → ACTIVE → RETIRING → RETIRED; failed preparation retires candidate only, failed release remains RETIRING/quarantined. Generation publication after completed adoption; no stale callback mutates current owner. No competing mechanics authority.

## Qualification registry

| Family | Existing evidence / target | New execution status |
|---|---|---|
| L01 cold start/exit | ordinary Workbench, graphical and headless fresh processes | NOT RUN |
| L02 script/extension | #788 reduced fixture; #853 CDB; proposed static/preload isolation | historical readback only |
| L03 native World | construct/step/capture/replace/fail/release | NOT RUN |
| L04 worker/pool | #815 6,000 joined lifetimes; Windows precise polling 2,000 without handle growth | NOT RUN |
| L05 mechanical | #863 owned session, leases, shape/query lifetime, dependent World2D | NOT RUN |
| L06 transactions | candidate cancellation/refusal/failed cleanup/old owner retention | NOT RUN |
| L07 generations | stale command/observation/callback/receipt refusal, slot reuse | NOT RUN |
| L08 coherent matter | #851 fragment, geometry, occupancy and material retirement | NOT RUN |
| L09 vehicles | #816/#860/#861 assemblies, restore and shutdown | NOT RUN |
| L10 derived cache | #864 frontier one byte/resident cell; invalidate through replacement | NOT RUN |
| L11 persistence | #848 transaction writer; capture interruption and failure recovery | NOT RUN |
| L12 custody | independent original #853 readback and 11 refusal controls | PASS for scoped readback; original runtime FAIL |

Runtime sensitivity controls remain to be implemented and executed. Do not count the receipt tests as application lifecycle tests.

## Preregistered next experiment proposal

First reproduce archived equipment and reduced fixture with original binary identities and standard import/watchdogs. Run #853 100 baseline and 100 candidate ordinary processes, interleaved in balanced blocks on the same host when feasible, no stop-on-success. Retain original archive identities and actual attempt; report separate invalid/incomplete counts. Each arm must have all registered indices. Diagnostic CDB/PageHeap or source-symbol builds must be separate, bounded and not included in ordinary denominator. Use only owned test processes. Reuse exact production runtime and established runner; do not substitute newly built binaries without labeling the change. Two-arm zero/100 still allows a one-sided 95% bound of approximately 2.95%. If actual engine source/symbol image differs, use it for attribution only until matched.

Isolation priorities: reduced fixture; matched extension initialization-only diagnostic projects (neither/native/Rapier/both, preserve compatible script graph within each comparison); static references versus MainLoop ownership one at a time; identify release order and source-matched Godot function, allocation/free owner and surviving reference. Do not remove any mandatory production coverage. Obtain actual heap/thread/module diagnostics where possible. Existing native register_types.cpp has an empty SCENE-level terminator; this does not exclude binding deinitialization or RefCounted/resource cleanup. No speculative runtime fix.

Bounded proposed observation: event sequence, generation/session, phase, resource-family ID, create/request/ack/release counters, pending jobs and callbacks; scalar records only; fixed-capacity ring with explicit dropped-record count; disabled normal builds or explicit diagnostic switch. Measure overhead against uninstrumented runs. Live-object counts and allocated/retained memory separate from working set. No new instrumentation or overhead claim yet.

## Integration handover

- #838/#815/#800: preserve joined ownership guarantees and existing candidate/retired release ordering; run L03/L04/L06/L10 with fresh native/application builds. Do not add asynchronous destruction for latency alone.
- #840/#863: preserve selected Godot 4.7/addon 0.35.2/Rapier2D 0.35.1 and deferred-BVH correction; main-thread mechanical authority, separate pools, retained World2D on refusal, sticky quarantine. L04–L07 and L12, with separate compiler-descendant investigation. No replacement authority.
- #851/#852: require acknowledged material and occupancy transfer and coherent-body release before native World retirement; inject failed child construction and stale geometry. L06–L08.
- #816/#860/#861: retain static-state mitigation and generation fences, assembly/child/joint ownership, weather clock, save/reopen and actual exit. L07/L09/L11.
- #843/#862/#864: derived cache belongs to World, invalidate/rebuild, measure live allocation vs allocator retention. L03/L10. Do not alter botanical semantics.
- #798/#848/#849: inspect capture/observer/callback resource retention; no world-owning observer, check write acknowledgement and cancellation. L06/L11/L12.

Do not merge feature donors on this branch. Independent receipt verifier may be consumed after review; production corrections require specific causally supported patch and real Windows qualification. Owner physical acceptance separate. 
