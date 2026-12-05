# Independent selected-frontier qualification — first completed hosted groups

**Draft/HOLD.** This source-specific checkpoint reviews candidate `359ef65a8f754528cda3207ade903454ec6f436c` from [run 46850251237](https://github.com/techrote/cybersand/actions/runs/46850251237), against unchanged botanical control `867b31fcb3bee9a7b092e74641e30053fe1bb27a`. It supplements the [first kernel/epoch checkpoint](independent-qualification.md) and [its large-world adverse findings](independent-qualification-second.md). It does not replace either.

The five completed hosted workload families below contain 80 complete original native executions: ABBA at one, two, four and six configured workers, on the same host within each workload. The observer and fixed recipes are byte-identical to the original `megaflora_scale.cpp`; all builds use GCC 13.3, C++20, `-O2`, `-pthread`, with no optional census or oracle definitions. Source inventories, build logs, exact arguments, process results and original raw interval ledgers were independently reread. Every raw non-timing semantic/scheduling field matches across the control/candidate pair, apart from the explicitly retained dynamic observed-worker participation. Intermediate content ledgers and original native pixels also match. These scale captures do not supply a full CYPS byte stream for every large-world tick; separate exact full-state fixtures provide that additional form of evidence.

The underlying archives, compiler/source manifests, all worker rows, independent reviews and native source snapshots are in [the retained evidence packet](evidence/independent-frontier-hosted359/README.md). The [fresh morphology and performance atlas](atlas-frontier-hosted359/README.md) retains actual original native renders.

## Active growth and latency

The native active phase is defined by at least one visited cell or an active block after the tick. It includes biological development, material interactions and scheduler work; it is not a botanical-kernel-only timer. Equal semantic horizons and all recorded work must complete before a ratio is admitted.

| Original workload | One worker | Two workers | Four workers | Six workers |
|---|---|---|---|---|
| Fungi 512 × 512 | 2.698× | 2.656× | 2.691× | 2.683× |
| Forest 512 × 512 | 2.749× | 2.594× | 2.544× | 2.529× |
| Monument 512 × 512 | 2.951× | 2.937× | 2.965× | 2.949× |
| Rested cut 2048 × 1024 | 3.035× | 2.865× | 2.720× | 2.698× |
| Fungi 8192 × 1024 | 2.380× | 2.266× | 2.205× | 2.230× |

Each figure is the ratio of the two roles' median throughput over their two complete ABBA observations. There are four available logical CPUs on each host. Six configured workers therefore do not mean six simultaneously available cores. Cases on different hosted machines are independent matched comparisons; differences from the earlier `85fc` campaign do not isolate the frontier's incremental contribution.

The following latency columns are for one worker. Active p99 is the median of the two observed per-run p99 values, while the rest column keeps the worst tick across both runs of each role. Original p50, p95, p99, maxima, total native time, complete elapsed time and worker participation distributions remain in the raw packet.

| Workload | Hosted CPU | Final botanical cells | Ticks | Active p99, ms | Worst rest tick, ms |
|---|---|---|---|---|---|
| Fungi 512 × 512 | Intel 6975P-C | 8,323 | 8,192 | 1.4533 → 0.5524 | 0.23281 → 0.01691 |
| Forest 512 × 512 | Intel 6975P-C | 47,847 | 32,768 | 10.4239 → 3.9961 | 0.26641 → 0.02205 |
| Monument 512 × 512 | Intel Platinum 8573C | 23,841 | 32,768 | 6.6075 → 2.0960 | 0.20903 → 0.06537 |
| Rested cut 2048 × 1024 | AMD 9V45 | 58,227 | 49,152 | 18.9000 → 6.5699 | 0.41554 → 0.01697 |
| Fungi 8192 × 1024 | Intel 6975P-C | 274,880 | 8,192 | 36.5699 → 18.1185 | 7.50802 → 0.18155 |

## Rest improvement and the retained AMD regression

Total resting work becomes cheaper in all five reviewed families:

| Original workload | One worker | Two workers | Four workers | Six workers |
|---|---|---|---|---|
| Fungi 512 × 512 | 1.831× | 1.774× | 1.859× | 1.789× |
| Forest 512 × 512 | 1.724× | 1.764× | 1.809× | 1.764× |
| Monument 512 × 512 | 1.726× | 1.745× | 1.703× | 1.812× |
| Rested cut 2048 × 1024 | 1.140× | 1.123× | 1.089× | 1.116× |
| Fungi 8192 × 1024 | 2.196× | 2.271× | 2.081× | 2.228× |

Removing periodic epoch-reset scans improves the tail and total rest cost. That does not make every ordinary resting tick faster. The AMD EPYC 9V45 cutting case has a material adverse result when epoch-wrap ticks are separated:

| Original workload | One worker | Two workers | Four workers | Six workers |
|---|---|---|---|---|
| Fungi 512 × 512 | 1.165× | 1.112× | 1.176× | 1.115× |
| Forest 512 × 512 | 1.097× | 1.153× | 1.180× | 1.132× |
| Monument 512 × 512 | 1.145× | 1.159× | 1.131× | 1.232× |
| Rested cut 2048 × 1024 | 0.833× | 0.817× | 0.784× | 0.812× |
| Fungi 8192 × 1024 | 1.056× | 1.079× | 1.018× | 1.062× |

The cutting case retains only 78.4–83.3% of the control's ordinary non-wrap rest throughput. Its all-rest throughput still improves by 8.9–14.0%, and its one-worker worst rest observation falls from 0.415536 to 0.016966 ms. Both statements are required to describe this result. The currently selected source remains frozen while that negative is investigated; no cache-miss, frequency, contention or bandwidth cause is claimed without measurement.

![Active, total-rest and ordinary-rest throughput](evidence/independent-frontier-hosted359/phase-comparison.png)

## Broad cutting response and separate paid local repair

The registered long-rest fixture retains the same 2048 × 1024 authored setup and the broad rectangle `[256,789,1536,3]`. Consecutive pre-cut rest begins at tick 8,294. At tick 32,768 it removes 2,670 actual botanical cells; the response takes exactly 691 active ticks and 29,794,123 visited cells, returning to final rest at tick 33,459. Maximum simultaneous response activity is 37 chunks and 398 blocks. Those counts are not a unique touched-area or activation-radius measurement.

| Workers | Control response, seconds | Candidate response, seconds | Response throughput |
|---|---|---|---|
| 1 | 3.880691 | 1.763030 | 2.200× |
| 2 | 2.236831 | 1.071955 | 2.087× |
| 4 | 1.939434 | 0.974591 | 1.990× |
| 6 | 1.901779 | 0.977258 | 1.946× |

The 3.035× one-worker active-phase speedup includes growth before the cut; **2.200×** is the isolated damage-response speedup. No new measurement in this scale packet proves paid regrowth into the erased coordinates. The old 8,192-tick pre-cut fixture remains a distinct refusal, because exact optimisation does not make its semantic precondition occur earlier.

Paid local repair has a separate, smaller positive specimen in [the original local-clipping packet](local-clipping.md). Independent readback of all four control/candidate and one/four-worker runs checks all 19 original files per run. A single actual aerial Oak stem cell is replaced after one tick; the native landscape returns to rest after 29 response ticks, with 47,615 visits and at most 12 simultaneously active blocks. Its final nutrient credit is 29,403: starting credit 29,420 minus 16 removed with the cell and one spent on repair. Root locations, species, development and support remain unchanged. That specimen demonstrates paid repair; it is not a substitute for the broad-cut or historical refusal.

## Native memory envelope

These measurements are Linux native subprocesses. Each RSS range contains the two complete one-worker observations for that role, captured by OS `wait4`; no GUI, Windows working-set or GPU allocation is included. All values below use MiB, not decimal megabytes.

| One-worker workload | Control child RSS, MiB | Candidate child RSS, MiB | Native owned estimate, MiB | Resident cell estimate, MiB |
|---|---|---|---|---|
| Fungi 512 × 512 | 92.11–92.20 | 92.46–92.49 | 86.269 → 86.613 | 2.254 → 2.254 |
| Forest 512 × 512 | 93.14–93.22 | 93.43–93.48 | 86.520 → 86.895 | 2.505 → 2.505 |
| Monument 512 × 512 | 92.83–93.04 | 93.10–93.21 | 86.269 → 86.613 | 2.254 → 2.254 |
| Rested cut 2048 × 1024 | 219.04–219.07 | 222.88–223.03 | 100.320 → 102.418 | 16.282 → 16.282 |
| Fungi 8192 × 1024 | 186.94–186.96 | 194.38–194.39 | 148.372 → 156.465 | 64.250 → 64.250 |

The native owned estimate includes reserved storage and scratch capacity. It is not equivalent to resident physical memory or an allocator leak. The resident-cell estimate is the existing compact cell/activity/temperature accounting and intentionally does not stand for all transient scheduler memory. The cache adds a bounded byte per resident cell plus chunk metadata; the 8,388,608-cell aligned envelope contributes 8 MiB of cache payload. For the completed 8192 × 1024 fungal scene, the native owned estimate rises by 8,486,944 bytes while the persistent cell representation remains eight bytes. The complete exact byte values and both RSS samples are in `memory-summary.json`.

## Correctness, registered retention and qualification limits

The fresh actual MSVC run independently passes 16 source comparisons and 16 worker comparisons after rereading every original physical/canonical file, trace and process log. The portable comparison binary manifest passes the strict source, fixed-apparatus, compiler-flag and x64-PE checks. Both ready native executables use the explicitly recorded static `/MT` runtime; the exact MSVC comparison retains the ordinary `/MD` build. These are native component findings, not extracted full-application acceptance.

The default-enabled `ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff` source has the same `native/include` and `native/src` trees as integrated `359ef`. Its four original 32,768-tick Oak, Redwood, Banyan and Willow specimens independently retain 84 decoded physical/canonical/render file pairs and 24 semantic observations. Population/aerial-height achievements remain Oak 18,799/249, Redwood 58,323/744, Banyan 36,214/210 and Willow 17,950/146. The independently retained [default-frontier colony packet](evidence/colony-preservation-frontier-ce75/README.md) adds 54 exact files for hanging, aquatic, wetland and recovery fixtures. The raw local-clipping packet is explicitly bound to the earlier `ab9` explicit-cache build; its source identity is not relabelled as `359ef`.

The fresh registered ordinary-material comparison uses its accepted baseline `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, which differs from the botanical control. Independent replay of the original committed reducer and verifier reproduces 108 raw processes, 24 groups, all 12 unchanged 95% numeric/tuple gates and all 12 worker-parity groups. Minimum throughput retention is **97.4652%**, for active liquids 512 × 512 with four workers on Intel Xeon 6975P-C. All recorded tail-review ratios remain below the registered 1.10 trigger. This fresh Intel observation does not resolve the historical 93.3524% AMD result or the 94.3084% historical sparse-rest result; both remain retained.

At this checkpoint, the fresh full 2048/8192 forest ABBA shards, full inherited botanical cost campaign, Linux application completion, Windows application completion and independently extracted owner archive are still separate pending evidence. No comprehensive campaign pass, physical Ryzen/TITAN acceptance or Wave Flow live-state continuation is inferred from these five native groups. Original failed cost campaigns, the earlier `85fc` 8192 single-worker 600-second incompletion and the old cutting refusal remain available unchanged.
