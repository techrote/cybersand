# Ordinary-material latency-tail investigation

Date: 2026-12-03. Mission: MATERIAL-RENAISSANCE-ADMISSION-CLOSURE-003.

**Disposition: HOLD — CORRECTIVE ENGINEERING REQUIRED.** The fresh complete original campaign reproduces the independent p99 failure on **AMD EPYC 7763**, the originally adverse processor model. The median-throughput floor passes, counted work remains identical, and the affected measurement contains no epoch rollover. The selected production source is `58186571629d0eba0cd9616b14b04b60921c77a5`, tree `ded21457c3c6dbdee19a1c0c52032825272bafb5`. Both narrow corrective experiments remain unselected.

The [machine-readable companion](ordinary-material-performance.json) preserves historical and fresh dispositions separately. The [complete final-source review](performance/final-source-581865/ordinary/independent-ordinary-review.json) retains every group, repeat, percentile, worst tick, work observation and actual worker population. A successful original workflow job enforces the registered median floor; it does not close the independent tail requirement.

## Fresh source-matched reproduction

[Campaign 47066389080, attempt 1](https://github.com/techrote/cybersand/actions/runs/47066389080), job `144114772384`, executed the complete original matrix against ordinary control `2e8d81dd9510657e537e52a6e9e493e9576bf89c` and the final selected source. Its host reports AMD EPYC 7763 64-Core Processor, four logical processors, Linux 7.0.0-1020 Azure and GCC 13. The independent reread verifies **108 processes, 156,672 semantic intervals and 24 scene/extent/worker groups**.

The original [artifact 15701189590](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15701189590) contains 185,210 bytes, SHA-256 `10e47639604e2c402538a7dd70ef4e86c394d69d6e758d85842f35fe61828027`. Its original raw report, JSONL execution records and compressed interval identities remain preserved. Every value below was independently recomputed from those original bytes using the frozen source's percentile and throughput definitions.

Minimum ordinary median-throughput retention is **0.9696320210333581**, above the unchanged 0.95 floor, at 2048×2048 active liquids with four workers. For the specifically adverse **512×512, four-worker active-liquid** condition, throughput retention is **0.9770993636741896**, p95 ratio is **1.0179446692116128**, and p99 ratio is **1.11289273209581** against the unchanged 1.10 trigger.

| Source | Repeat | Semantic ticks/s | p50 (ms) | p95 (ms) | p99 (ms) | Worst tick (ms) | Peak process RSS (bytes) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Registered control | 0 | 173.347152406 | 5.748616 | 6.172425 | 6.491606 | 7.257103 | 52,670,464 |
| Registered control | 1 | 171.274586400 | 5.815742 | 6.287494 | 6.646070 | 7.437238 | 52,600,832 |
| Registered control | 2 | 169.017095198 | 5.830654 | 6.831041 | 8.104272 | 9.224478 | 52,543,488 |
| Final source | 0 | 167.352289385 | 5.976750 | 6.400321 | 7.396363 | 7.766210 | 52,604,928 |
| Final source | 1 | 160.904248893 | 6.102525 | 7.080344 | 7.589791 | 7.704220 | 52,719,616 |
| Final source | 2 | 168.336131262 | 5.966932 | 6.245899 | 6.455002 | 6.479426 | 52,604,928 |

The statistic is a ratio of medians of original per-repeat p99 observations, not a percentile calculated after pooling conditions. The six processes share seed 807, the original 32 warm-up and 128 measured ticks, four participating workers, setup/final tuple identity, 7,571,256 visited cells, 4,404,848 moved cells, 8,192 scheduled cores and water quantity 7,050,240. No measured tick crosses an epoch rollover. Process RSS is recorded as actual process memory, separately from certificate payload, requested allocation and maximum reservation estimates.

The fresh repeat populations overlap: the control's largest p99 is above all three final p99 values, and one final p99 falls below all three controls. This differs from the historical strict separation and is retained explicitly. It does not dismiss the new registered median-tail failure as host variability. The adverse condition has now exceeded its trigger in two independent original campaigns on the same processor model. Neither the receipts nor the supplementary profiling establish a unique causal mechanism.

The five other active-liquid extent/worker conditions have p99 ratios from 1.0062094440 to 1.0645329103 and remain separate in the full review. Sparse-rest gains and candidate-only ecological observations are likewise retained separately. No favorable average across them substitutes for the adverse 512/four-worker requirement.

## Historical failure and rejected mechanisms

The historical original campaign is run `47004333542`, job `143906277549`, artifact `15672553848`, against frozen material source `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`. Its recovered original archive is 184,311 bytes, SHA-256 `f5b587879908fd479c8ddd5738770a34a2ff70c008af3ec6b54fb93b24e13105`, retained at evidence commit `f61556f05881d45bf77b1080b2c68396f1ff3510` under `docs/operations/megaflora/performance-002/final-hosted-6571/final-6571-ordinary/original.zip`.

| Historical adverse condition | Registered control | Frozen material source |
|---|---:|---:|
| Median semantic throughput (ticks/s) | 171.702052939 | 165.061978387 |
| Median p50 (ms) | 5.818521 | 5.977871 |
| Median p95 (ms) | 6.154573 | 6.703557 |
| Median p99 (ms) | 6.404904 | 7.121700 |
| Per-repeat p99 (ms) | 6.357525; 6.404904; 6.907891 | 7.075867; 7.121700; 9.177832 |

Its throughput retention was **0.9613279256808945**, and its p99 ratio was **1.1119136211877647**. All three candidate p99 values exceeded all three controls. Work and physical tuples agreed, and there was no epoch rollover. The original causal review at `docs/operations/material-convergence-002/final-evidence/ordinary-tail-causal-review.json` remains authoritative for that historical population.

Earlier rejected implementations were recovered before new native work. The explicit ordinary early return enlarged the measured `update_cell` frame and lost throughput. The local full-bookkeeping and miss-only cache outlines reduced forest throughput in their recorded populations. A later hosted GCC 13 miss-only observation recovered forest performance but did not close the original AMD tail. Their original patches, observations and selection decisions remain under `docs/operations/megaflora/performance-002/` at the same immutable evidence commit. They were not selected or overwritten.

## Separately qualified kernel-boundary experiment

The complete experimental evidence is preserved on the separate branch at [evidence commit fb54321e89745a6aa2a3eb01d483068be264759b](https://github.com/techrote/cybersand/blob/fb54321e89745a6aa2a3eb01d483068be264759b/docs/audits/material-renaissance-admission-closure-003/ordinary-material-tail-investigation.md). Its native source is `c6ec40d9608d5dcac75b21d959b0288a495e746f`, with local counterpart `d7907dc86aa9834582ce571802403bf552f96bea`; both have tree `c690e8667b27a50f8904c6e77215a1154f7e8827`. The API-authored and local execution identities remain distinct. This evidence-only update does not import that native ancestry.

The implementation extracts the unchanged Megaflora rule body into a private helper. It preserves shared pair-reaction ordering, material/location/effect/cursor inputs, temporal eligibility, quantity mutation tags and certificate-evaluation guards. It changes no botanical law, local proposal bound, allocation policy, invalidation contract, worker scheduling, persistence or cell storage. Ordinary worlds keep demand-allocated certificates and no botanical payload in non-botanical chunks. The literal include body is byte-identical. Independent semantic review found no changed control flow.

Actual production-binary disassembly shows a narrower ordinary dispatcher:

| Compiler / measured object | Frozen source | Experiment |
|---|---:|---:|
| GCC 14.2 dispatcher symbol bytes | 73,205 | 58,328 |
| GCC 14.2 dispatcher prologue reservation (bytes) | 696 | 376 |
| GCC 13.3 dispatcher symbol bytes | 47,494 | 37,021 |
| GCC 13.3 dispatcher prologue reservation (bytes) | 792 | 472 |

The helper introduces its own botanical call frame. These prologue reservations describe generated instructions, not complete transitive stack usage or process memory. They support a testable code-generation mechanism and do not establish the cause of the original AMD failure.

Eight additional local instrumented ABBA observations preserve state and counted work, with zero botanical visits and zero epoch-clear cells. Execution occupies median fractions of 96.234% for frozen source and 96.161% for the experiment; preparation is approximately 1.62%/1.53% and merge 2.00%/2.08%. The modified observer, every phase row and its identity are retained in the separate experiment. These instrumented observations on the shared Intel host are not production timing or AMD causal attribution.

The uninstrumented local experiment ran 72 processes and 9,216 measured intervals on a shared Intel Xeon Platinum 8573C, affinity CPUs 5–8, with 12 rotating/reversed repeats per source. For 512/four-worker liquids, experimental throughput versus frozen source is 1.008344× while p99 **worsens to 1.039858×**. For 1024/four workers the corresponding values are 1.009206× and 0.917362×; the experiment's 138.885384-ms worst tick remains recorded. Shared host contention is a limitation of that supplementary population, not an explanation substituted for the registered AMD failure.

A bounded hosted experiment then completed 108 processes and 13,824 original measured intervals on **AMD EPYC 9V74**, GCC 13.3, [run 47062397189](https://github.com/techrote/cybersand/actions/runs/47062397189). At 512/four workers, experiment/control throughput is 0.9806006861× and p99 is 1.0041528930×; experiment/frozen values are 1.0010152705× and 0.9888474165×. The frozen source itself has a 1.0154780973 p99 ratio on that host, so the original 7763 failure was not reproduced there. The complete raw archive, source inventories, binaries, all 12 per-repeat results and independent reduction remain linked from the experimental record. A different AMD model's favorable observation does not close the original requirement.

## Exactness, botanical preservation and bounded host search

The experiment's complete three-oracle local matrix passed 80 processes, 40 source comparisons, 60 worker comparisons, 2,700 literal pairs and 27,400 trace pairs. Five additional native regression executables passed, covering mutations, allocation refusal/residency, Megaflora state, species and living rules. The cache-disabled quick matrix passed 32 processes, 16 source and 16 worker comparisons, 864 literal pairs and 2,688 trace pairs.

A separate local ASan/UBSan replay completed the same quick population with leak detection disabled. The original ptrace/LeakSanitizer refusal and a filesystem-full interrupted replay are both retained. **Local leak detection remains unqualified.** These candidate results are distinct from the fresh final-source Linux sanitizer and actual Windows MSVC populations in [the final-source native review](performance/final-source-581865/README.md).

Eight complete original 32,768-tick forest-512 windows, two ABBA blocks at one worker, compared the experiment against frozen `6571` within the unchanged 600-native-second budget. Every window ended with 47,847 botanical cells and equal work. Experiment/frozen active-growth throughput is 0.9958918712492696× and non-wrap mature-rest throughput is 1.0326814269813880×. This establishes local preservation for that fixture; it does not substitute for every extent, Windows or the original botanical-control matrix.

The separately preregistered original-7763 host screen allowed four sequential standard GitHub-hosted allocations and stopped at its cap. Actual processors were AMD 9V74, AMD 9V45, Intel 6975P-C and Intel 6975P-C. Each original receipt was retained. **Zero timing processes executed under that screen**, and no fifth allocation is authorized. The final original campaign's subsequently observed 7763 result is an independent production-source qualification; it is not a candidate comparison under the exhausted screen. The distinct [AMD-family mature-rest renewal](performance/amd-mature-rest/README.md) subsequently completed all 16 original botanical processes on AMD EPYC 7763 in its first eligible allocation. It supplies fresh final-source AMD mature-rest coverage and does not reopen the tail search or change the ordinary p99 disposition.

## Separately retained dispatch-value counterexample

A second narrow experiment is retained at [evidence commit `83f1cb50dcae9e4885a733493875860ed5ed824b`](https://github.com/techrote/cybersand/blob/83f1cb50dcae9e4885a733493875860ed5ed824b/docs/audits/material-renaissance-admission-closure-003/performance/dispatch-value/README.md), on `experiment/material-closure-003-dispatch-value`. The actually tested native source is `eec95775ec44283f4aae5f31cf0c01913cc97fef`; its separately identified API-authored alias is `1a2bf517de9c411041dd1a1348efbb7d038baa33`. Both native trees are `fd0bd2674828b732b3fc1371345619e8de89800f`. This principal evidence record links that experiment without importing its native ancestry.

It passes the existing immutable kernel and material byte classifications together in a private transient value. No rule body, persistent World or cell field, classification frequency, recursive Combustible redispatch, certificate/literal path or mutation authority changes. Actual GCC 14 Linux SysV disassembly moves the cursor argument into R9 and removes one argument push, but replaces that push with eight bytes of alignment padding. The ordinary call still adjusts its outgoing stack by 16 bytes. The rule-kernel prologue reservation decreases from 696 to 680 bytes while its symbol grows from 73,205 to 73,278 bytes. The main cell-update symbol grows from 918 to 927 bytes and its 168-byte reservation does not change. These observed compiler effects do not establish reduced ordinary dispatch cost.

The preregistered uninstrumented comparison executes all **108 original processes and 13,824 intervals** on the shared Intel Xeon Platinum 8573C host, affinity CPUs 3–6, with GCC 14/O2. Three sources, three liquid conditions and twelve rotating/reversed repeats preserve the original seed 807 and 32+128 semantic-tick windows. Every original process receipt, binary identity, exact state/work observation, percentile and worst tick was independently reread. All samples are retained, including the adverse results below.

| Active-liquid condition | Experiment/frozen throughput | Experiment/frozen p99 | Experiment/original-control p99 |
|---|---:|---:|---:|
| 512×512, four workers | 1.017608119× | **1.092182908×** | **1.123209032×** |
| 1024×1024, four workers | 1.012108568× | 0.841962570× | 0.966011811× |
| 512×512, one worker | **0.977314675×** | **1.134380805×** | 1.056645856× |

The modest four-worker 512 median improvement accompanies a worse tail, and the one-worker condition worsens in both throughput and p99. The complete raw evidence contains 667 files in two lossless archive parts, with all three actual binaries, native inputs, disassemblies and original process outputs. A separately linked quick exactness witness contains 32 executed processes, sixteen source and sixteen worker comparisons, 864 literal pairs and 2,688 trace pairs. It does not establish botanical performance preservation, Windows execution or original AMD tail admission. The experiment remains unselected, and no additional host allocations were authorized to seek a favorable timing result. Earlier full botanical-path and miss-only helper outlines were recovered and compared; they are separate historical experiments with their original adverse outcomes retained.

## Engineering handover

The lead result is the fresh final-source **1.11289273209581 p99 ratio on AMD EPYC 7763**, preserving the historical failure and passing median floor. Periodic clearing cannot explain the affected no-wrap interval. The examined dispatch and phase evidence has not demonstrated a sufficient narrow correction on the originally adverse host. The tested helper extraction and packed dispatch value remain separate because neither establishes that resolution.

### What the evidence establishes

Both original 7763 campaigns show strict separation of all three per-repeat p50
values: every candidate p50 exceeds every control p50. The historical and fresh
median p50 increases are approximately 2.74% and 2.77%. The p99 populations differ
more: historical separation is complete, while the fresh observations overlap.
This supports investigating a small steady execution cost alongside variable
tails. It does not identify cache misses, worker completion skew, synchronization
or host contention as the cause.

The instrumented Intel phase sample establishes zero botanical visits and zero
epoch-clear cells in that sample, with approximately 96% of elapsed time in
execution. It does not establish the corresponding AMD phase breakdown. The
compiler observations establish code size, prologue reservations and argument
placement. The adverse uninstrumented outcomes show that reducing one of those
quantities is insufficient evidence of a tail correction. No accepted result
isolates an AMD instruction-cache, allocation or worker-scheduling mechanism.

### Next comparison prerequisites

A successor should begin with a narrow attribution experiment on the original
adverse condition. Separate any development-only dispatch/kernel or worker-finish
observations from uninstrumented production timing; retain the instrumented
source and observer identities. If hardware counters or detailed scheduling
observations are unavailable, record that limit. Use the observed cost to justify
the correction while preserving the single authoritative native kernel. The
complete-path and miss-only botanical outlines already have recorded adverse
preservation outcomes; repeating them without a new demonstrated mechanism adds
no closure evidence.

Register the following before observing a new candidate's timing:

| Comparison input | Required identity or condition |
| --- | --- |
| Historical ordinary control | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |
| Frozen #876 reference | `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` |
| Current selected reference | `58186571629d0eba0cd9616b14b04b60921c77a5`; native implementation remains unchanged |
| Corrective candidate | Exact immutable commit, tree, complete native/apparatus inputs and actual binary hashes |
| Primary adverse platform | Actual AMD EPYC 7763, Linux, four logical processors; record observed host image, affinity and contention |
| Production build | Original GCC 13 recipe: `g++-13 -std=c++20 -O2 -pthread`; identical remaining build inputs/flags for all roles, with the actual compiler version recorded |
| Scientific interval | Original `active_liquids`, 512×512, seed 807, 32 warm-up ticks and 128 measured ticks |
| Worker population | Four requested and four participating workers; retain all worker observations |
| Work/state checks | Original setup/final tuples; 7,571,256 visited cells, 4,404,848 moved cells, 8,192 scheduled cores and water quantity 7,050,240 per repeat; no measured epoch rollover |
| Observation policy | A bounded repeat count and counterbalanced source order fixed before execution, retaining every supported and unsupported host receipt, process, interval and adverse sample |

Keep 512/one-worker and 1024/four-worker observations separately identifiable:
the dispatch-value experiment demonstrates that those sensitivities can move in
opposite directions. The original complete matrix remains the admission
population. A targeted subset cannot replace it. Both exhausted/completed host
allocation protocols remain closed; this handover does not launch or reopen one.

### Selection and refusal criteria

- A complete original adverse-host comparison must satisfy the unchanged
  **candidate/control p99 ratio ≤1.10**, calculated as the original ratio of
  medians of per-repeat p99 values. The applicable original median-throughput
  retention floor remains **≥0.95**. Keep p50, p95, p99, worst ticks, per-repeat
  throughput, work, worker counts, epoch observations and memory visible; do not
  pool unrelated groups or discard outliers.
- Any tuple/work difference, changed semantic interval, incomplete required
  window or mismatched source/build identity invalidates that comparison. A
  different CPU model, instrumented timing, or a run where the unchanged reference
  does not reproduce the adverse condition is supplementary evidence; it cannot
  establish the correction by itself. A better median with a worse p99 does not
  satisfy the tail requirement.
- Targeted timing can nominate a candidate only. Principal selection requires
  the corresponding three-oracle exactness and worker population, applicable
  cache-disabled/allocation-refusal/invalidation tests, sanitizer and Windows
  MSVC execution, and retained catalogue/persistence contracts. Preserve zero
  botanical certificate payload in ordinary non-botanical chunks, demand
  allocation, literal fallback, temporal hazards and same-job mutation vetoes.
- Compare active growth, non-wrap mature rest and damage response against the
  unchanged selected source and the registered botanical control
  `867b31fcb3bee9a7b092e74641e30053fe1bb27a`, retaining the original extents,
  semantic windows and budgets. A substantial botanical or memory regression
  refuses automatic adoption even if the ordinary tail improves. Do not invent
  a new botanical tolerance after seeing results; document any proposed tradeoff
  for explicit review. The incomplete largest one/two-worker control windows and
  original early-cut failure retain their separate dispositions.
- After a correction is selected, freeze its final cumulative source and rerun
  the complete original ordinary matrix and applicable final-source gates.
  Source-bound runtime publication still requires all applicable admission
  requirements; neither this engineering plan nor a favorable subset authorizes
  it. Keep a candidate separate if the original tail cannot be confidently
  resolved.

**No tested corrective native candidate is adopted.** The selected demand-allocated
architecture remains unchanged. Any acceptance-contract change requires owner
adjudication; this record makes no such change.

Maintain the principal Draft/HOLD disposition, preserve all historical and fresh records, and do not publish through an altered admission gate. Physical owner acceptance remains separate and incomplete.
