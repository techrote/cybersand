---
title: RR002 execution continuity and evidence recovery
status: Current
document-kind: reference
scope: Executor reset, durability boundary and recovery rules for this research session
canonical-for: [rr002-execution-continuity]
last-reviewed: 2026-11-30
related-documents: [README.md, methodology.md, application-protocol.md]
---

# Execution continuity

## Observed interruption

The session began at approximately 13:55 UTC on 30 November 2026. At approximately 14:31–14:33 UTC, the shared executor became unavailable: calls reported a disconnected exec-server transport and a failed recovery. The environment became callable again by 14:34 UTC. Its temporary filesystem had been reset. The cause of that reset was not established by this mission.

Other missions' original checkouts on the surviving workspace were still present and were left unchanged. This mission's isolated temporary worktrees, unpublished Git objects and raw measurements had been on the temporary filesystem and were no longer available.

The durable remote checkpoint at that point was `e140d284b087e55ab96e26769a98238dfd4844a4`, on the requested integration branch, with Draft/HOLD PR [809](https://github.com/techrote/cybersand/pull/809). It contained the research index, methodology and frozen programme/runtime identities. Later local specialist and integration commits had not yet been published.

## Evidence rule after recovery

Pre-reset measurements mentioned in investigator messages or tool output are **transcript-retained observations** when their original raw files are unavailable. They are not represented as a complete reproducible measurement archive. Source-derived findings remain independently inspectable at their pinned upstream/application commits.

Reconstructed apparatus receives a new content identity. A fresh run with that apparatus is a new experiment, even if it repeats the previous question and fixture. Missing per-frame traces, distributions, hashes or timing samples are never recreated from rounded summaries.

The most consequential structural, hydromechanical and application experiments are being rerun. Final conclusions must identify which have fresh raw evidence and which remain limited to transcript evidence.

## Local checkpoints affected

| Workstream | Last known local checkpoint or stage | Recoverability immediately after reset |
| --- | --- | --- |
| Principal integration | `adfa21e6e` after specialist cherry-picks; newer application tools uncommitted | Remote initial checkpoint survived; later work required reconstruction |
| Structural | `4b9672a03`, following `7ea7abd04`, `def6e419a`, `cd0549aed` | Full trace files unavailable; source patches and selected output remained in conversation |
| Hydromechanics | Initial `48b1ad752`; expanded 54-case adapter investigation and active-mask harness | Initial and expanded raw files unavailable; active-mask harness had not run |
| Computational | `816b39853`; later small joint-check additions | Source reconstructable from tool output; formal scaling campaign had not started |

These abbreviated identities document what existed locally; they are not downloadable remote commits.

## Recovery arrangement

The replacement worktrees remain isolated from production branches. Their common Git metadata now resides on the surviving workspace filesystem. Substantive source changes are committed frequently, and compact original evidence is retained there or committed promptly. Remote checkpoints are published through authenticated Git data operations because the shell lacks a GitHub push credential.

Both accepted Linux runtime hashes were reverified against the original content-addressed donor objects after recovery. The new checkouts refer to those exact read-only bytes. No runtime was rebuilt, repinned or relabelled.

The initial filesystem was already nearly full. Evidence and checkpoints are kept compact; generated imports, private profiles and runtime copies do not become repository artifacts. Any subsequent interruption or limitation is recorded here rather than silently folded into successful execution.

## Later interruptions and exact publication

The first reactive entry process ended with SIGKILL without runner timeout or a final result. Its recorded prefix and the completed same-source repeat are retained separately in the [application findings](application-findings.md). No cause is established. A completed repeat does not retroactively complete the interrupted process.

Subsequent disk pressure was addressed by removing only verified duplicate raw copies after exact comparison with committed, recoverable originals. The principal's [197-file comparison](evidence/qualification/redundant-application-raw-reclamation.json) and the computational lane's corresponding record preserve those hashes. Other missions' files were not removed or changed.

Authenticated Git-data publication creates new commit metadata while preserving a verified complete Git tree. The [publication map](evidence/source-publication-map.json) records public checkpoints and known exact local/public tree correspondences. An original run's local checkout hash is retained honestly even when that intermediate commit is not directly resolvable on GitHub. Exact copied observer/runner files, configuration, public frozen production sources and specialist source capsules provide the reproducible experimental identities.
