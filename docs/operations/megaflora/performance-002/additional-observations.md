---
title: Additional source-bound material convergence observations
status: Current
document-kind: audit
scope: Complete largest forest comparison, actual AMD failure, retained early-cut control and rejected ordinary-return experiment
last-reviewed: 2026-12-03
related-documents: [README.md, evidence-supplement-01/manifest.json]
---

# Additional executed observations

**HOLD — corrective engineering required for the `5eb18cb3` / `d504f381`
native input set.** Its complete native input digest remains
`56ac634cc0a128fe46f0120df025edd55c8645f0128d34d0c9da9e1b0140b183`.
The cumulative hosted source below is
`a569b1b7fc236b488ac89170da91ad2958268b1f`; its native inputs match that set.
The actual registered ordinary-material campaign failed its unchanged 95%
criterion. A subsequent implementation must obtain fresh qualification; these
observations do not admit a later source by association.

The [supplementary manifest](evidence-supplement-01/manifest.json) authenticates
four closed campaigns and all their original reports, raw logs, native work
ledgers, source manifests and executable receipts. Its separate payload archive
does not replace or rewrite the earlier evidence archives. The same strict
reader verifies both bundles:

```sh
python3 tools/megaflora_performance/experiments/frontier-residency/materialize_evidence.py \
  docs/operations/megaflora/performance-002/evidence-supplement-01
```

## Completed original largest-world comparison

The restarted local comparison completed all four original 8192×1024,
one-worker, 32,768-tick windows under the unchanged 600-native-second budget.
The control is eager v3 from `ccfc0dac`; the candidate is the exact `5eb18cb3`
native input set. Each process started fresh, used identical GCC 14.2 `-O2`
normal builds, and ran on logical CPU 8 of the shared Intel Xeon Platinum 8573C
host. The original apparatus and source manifests are retained.

| Sequence | Native seconds | Completed ticks |
|---|---:|---:|
| Control A | 465.381352602 | 32,768 |
| Candidate B | 394.521193432 | 32,768 |
| Candidate B | 389.388983765 | 32,768 |
| Control A | 462.574140997 | 32,768 |

The ratio of median process throughputs is 1.183320× for active growth,
3.080334× for ordinary non-wrap rest, 3.078337× for total rest, and 2.668960×
for rest ticks at epoch rollover. Active p99 values are 66.713187 and
63.644978 ms for control, versus 53.871069 and 50.729773 ms for candidate.
The largest single active observations are 252.444656/217.142517 ms and
148.097593/200.132502 ms respectively. The retained report contains every
p50, p95, p99 and worst value; these distinct timing categories are not pooled.

An independent reader authenticated every compressed and original raw-file
identity, recomputed each native result, and compared every semantic work
column across all 32,768 rows. All four complete ledgers and intermediate
semantic censuses agree. Each run preserves 812,661 botanical cells, 11,522
final consecutive rest ticks and content hash `417c0de03731a2d1`.

The preceding interrupted largest comparison remains unqualified: it recorded
two completed processes followed by two processes killed with signal 9. No
aggregate ratio is assigned to that attempt. The fresh successful comparison
does not rewrite those results, establish an AMD speedup, or establish owner
machine performance.

## Actual hosted ordinary-material failure

Run `46993855507`, job `143868154258`, produced artifact `15666233492` on
AMD EPYC 9V45. The original archive is 147,538 bytes with SHA-256
`24621593042e264656e785261dd7c09fb98de91616490cc4fe4c2a19b9013b63`.
The independent reduction checks all 108 native processes, all 24 comparison
groups, original extents, warmups, tick counts, repeat ordering, executable
identities, setup tuples and final tuples. All required groups executed;
there is no skipped-case substitute.

`active_liquids`, 1024×1024, four workers retained **94.7906265003%** of the
baseline median throughput, below the required **95%**. The three baseline
throughputs were 84.8292831, 84.88715935 and 84.23644132 native ticks/s. The
candidate observations were 81.69280533, 79.65456940 and 80.41020891 native
ticks/s. Every candidate repeat was slower. Exact stored tuples and worker
parity still agree; this is a performance failure, not evidence of a native
semantic mismatch.

The 2048×2048 one-worker active-liquid group retained 96.65867191% by median,
while its p99 latency ratio was 1.1809212864. Its adverse tail remains visible
even though its median passes. Strong sparse-rest gains elsewhere in the same
campaign do not cancel either adverse observation. No noise waiver, rounded
threshold or host substitution is applied.

## Rejected explicit ordinary-return alternative

Local source `8fc1ba77057bebe33f6e09560bb1f9e78e7be4b8`, public identical-tree
source `cdc2ebc2642533606d09a44fc8c910e5ee871caf`, introduces a 19-line early
return for non-Megaflora dispatch. It is retained on an auxiliary branch and
is not selected. Its complete native input digest is
`f3bc1ef92d84b35004cc613d535d80e71a1a2362b7641ac5866bfab1b1ea098d`.

The full source-bound diagnostic passed 40 literal-control comparisons and 60
worker comparisons with the epoch, no-op frontier and resting-metadata oracles
enabled together. All original 1,024-tick fixture windows, stored cell tuples,
supported save bytes and restoration observations agree. Independent normal
build tests additionally cover direct mutation, prepared Worlds, pressure,
Wave, cooling, mask wakes, denied cache allocation and retirement.

Performance did not support activation. Fresh mirrored ordinary process
sequences used the unchanged registered fixtures, ticks and warmups, with a
fixed four-core affinity `[4,5,6,7]` for four-worker cases and CPU 8 for
one-worker cases. Every four-worker process reports four observed workers.

| Original ordinary fixture | Alternative / selected median throughput | Alternative / legacy median throughput |
|---|---:|---:|
| Active liquids 1024×1024, four workers | 0.910549× | 0.925564× |
| Active liquids 512×512, one worker | 0.982271× | 0.986436× |
| Active liquids 2048×2048, one worker | 0.982879× | 0.984081× |

The original full 512×512 botanical forest ABBA separately retained
0.996871× active growth and 0.986270× ordinary-rest throughput against selected
`5eb`. All four 32,768-tick windows completed and preserve native observations.
Normal GCC output increased the `update_cell` stack frame from 168 to 200 bytes;
the ordinary route also moved from fallthrough to a taken branch. This explains
why source-level early return is not itself proof of less generated work; it
does not prove a universal hardware cause for the observed loss.

These local GCC 14.2 results are bounded diagnostics on shared Intel hardware,
not a replacement for the complete hosted AMD retention campaign. They are
sufficient reason to reject this corrective experiment rather than activate
an unsupported performance claim.

## Preserved historical early-cut failure

The original registered 16,384-tick rested-cut fixture requires established
sleep before the cut at tick 8,192. Both one- and four-worker cumulative
candidate processes still refuse that cut because the preceding native tick
remains active. The guard is intentional. The active-cut and later monumental
rested-cut fixtures are separate registrations with different conditions.

The retained causal control authenticates all 95 native build inputs of the
historical complete-Megaflora-II runtime `e098bbf6` against pinned control
`867b31fc`. Its original one- and four-worker failure logs match the lazy
successor's refusal. The recipe and event definitions match, all 8,191
available semantic-work rows agree, and all five retained native censuses
through tick 4,096 agree. Dynamic task-stealing worker participation differs
in some four-worker rows and remains separately recorded. A complete stored
cell capture at tick 8,191 was not retained; that stronger comparison is not
claimed.

This establishes that the early-cut failure predates the optimization levels.
At tick 8,191 the common trace still records 61 moved cells, 1,703 visits,
three active chunks and 16 active blocks. Reporting that state as asleep would
change the required semantics or weaken the requirement.

The distinct later registered cut reaches complete sleep at tick 8,294, then
records 24,474 preceding consecutive rest ticks before removing 2,670 living
cells, 691 active response ticks, and eventual return to rest. That successful
later damage response is retained separately; it neither waives the original
early-cut failure nor establishes broad recolonisation of the erased cells.
