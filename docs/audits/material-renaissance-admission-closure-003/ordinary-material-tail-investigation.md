# Ordinary-material latency-tail investigation

Date: 2026-12-03. Mission: MATERIAL-RENAISSANCE-ADMISSION-CLOSURE-003.
Disposition: **Draft/HOLD — original AMD tail requirement remains unresolved.**

This record preserves the failed `ordinary-material-tail` requirement and adds
one narrow experimental implementation. It does not select that implementation
into the principal evaluator or transfer predecessor qualification to new source.
The machine-readable companion is [ordinary-material-performance.json](ordinary-material-performance.json).

## Authenticated original adverse population

The complete original archive at evidence commit
`f61556f05881d45bf77b1080b2c68396f1ff3510`, path
`docs/operations/megaflora/performance-002/final-hosted-6571/final-6571-ordinary/original.zip`,
was recovered and its 184,311 raw bytes independently hashed to
`f5b587879908fd479c8ddd5738770a34a2ff70c008af3ec6b54fb93b24e13105`.
It belongs to run 47004333542, job 143906277549, artifact 15672553848.
The affected six original observations, including all 768 per-tick intervals,
are retained in [original-amd-tail.json](performance/original-amd-tail.json).

The control is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; the frozen material
source is `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`. The host reports AMD EPYC
7763 and four logical processors. The active-liquid fixture is 512×512, seed
807, four requested and observed workers, 32 warm-up ticks and 128 measured
ticks. No epoch rollover occurs in that measured interval.

| Original observation | Registered control | Frozen material source |
|---|---:|---:|
| Median semantic throughput, ticks/s | 171.702052939 | 165.061978387 |
| Median p50, ms | 5.818521 | 5.977871 |
| Median p95, ms | 6.154573 | 6.703557 |
| Median p99, ms | 6.404904 | 7.121700 |
| Repeat p99 values, ms | 6.357525; 6.404904; 6.907891 | 7.075867; 7.121700; 9.177832 |

Median throughput retention is 0.9613279256808945; the unchanged floor is
0.95. The p99 ratio is 1.1119136211877647; the unchanged review threshold is
1.10. Every candidate p99 exceeds every control p99. Both sources visit
7,571,256 cells, move 4,404,848 cells, schedule 8,192 cores and retain 7,050,240
Water quantity. Their setup and final physical tuple digests agree. An epoch
clearing explanation alone therefore cannot account for this failure. Neither
shared-host variability nor compiler code layout has been established as its
cause by these receipts.

## Earlier rejected experiments

The frozen evidence was inspected before implementation, including the causal
review, additional observations, outline patches and hosted GCC 13 disposition.
Those experiments remain unselected. The explicit ordinary early return
increased the recorded `update_cell` frame and lost ordinary throughput; the
local full-bookkeeping and miss-only outlines also reduced active-forest
throughput in their respective local populations. The later hosted GCC 13
miss-only result recovered its forest performance but did not close the
original AMD ordinary tail. None of those records is overwritten by this work.

Their immutable paths at `f61556f05881d45bf77b1080b2c68396f1ff3510` are under
`docs/operations/megaflora/performance-002/`, including
`additional-observations.md`, `outlined-cache-experiment/`,
`outlined-cache-miss-experiment/`, and
`outlined-gcc13-hosted/selection-disposition.json`.

## Narrow kernel-boundary experiment

Local native commit `d7907dc86aa9834582ce571802403bf552f96bea` changes only
`native/include/cybersand/world.hpp` and `native/src/world.cpp`.
The private `update_megaflora_kernel` helper contains the existing literal
Megaflora switch body. `world_megaflora.inc` remains byte-identical. The shared
pair-reaction prelude still executes before the rule dispatch. The helper
receives the same material, location, effects, read cursor, contact-chemistry
eligibility and botanical evaluation pointer. The quantity mutation tag is
still the same Megaflora kernel tag. Its one temporal-lane predicate uses the
identical pure tick/coordinate expression. No material law, scheduling policy,
cache lookup, invalidation, allocation, persistence or cell layout is changed.

This is a different boundary from the rejected cache-bookkeeping outlines.
It addresses generated code associated with the ordinary rule dispatcher while
preserving the authoritative body used for botanical rules. A second specialist
reviewed its control flow, pair-reaction ordering, temporal lane, quantity tag,
cache-evaluation pointer and mutation guards and found no static semantic change.
The independent executed comparisons below supply the corresponding runtime
check; static inspection alone would not qualify it.

The GCC 14.2 production binaries show the following generated-code changes.
The reservation values are the prologue's `sub rsp` amount, not process memory
or complete transitive stack usage. They are compiler-specific observations.
Full symbol identities and prologue text are retained in
[gcc14-dispatch-machine-code.json](performance/gcc14-dispatch-machine-code.json).

| Source | `update_cell` symbol / reservation, bytes | Shared rule dispatcher symbol / reservation, bytes |
|---|---:|---:|
| Registered ordinary control | 328 / 136 | 23,752 / 232 |
| Frozen material source | 918 / 168 | 73,205 / 696 |
| Kernel-boundary experiment | 918 / 168 | 58,328 / 376 |

The separate botanical helper is 12,461 symbol bytes with a 440-byte prologue
reservation. The ordinary caller has not gained another early-return outline.
These machine-code observations support a testable mechanism; they do not prove
that this mechanism caused the original AMD p99 result.

## Actual uninstrumented local observations

The local host reports Intel Xeon Platinum 8573C, GCC 14.2 and Linux. CPU affinity
was 5–8. Other material and Rapier work shared the host, so this is neither an
exclusive performance host nor an AMD substitute. Twelve repeats per source
used rotating and reversed three-source orders, with four occurrences of each
source at each order position. All 72 processes completed naturally; all 9,216
original measured intervals are retained, including adverse spikes. The original
seed, setup, 32+128 tick windows and four observed workers were unchanged.

[The complete raw rows](performance/local-ordinary-runs.jsonl),
[execution identity](performance/local-ordinary-execution.json), and
[per-repeat reduction](performance/local-ordinary-summary.json) remain separate
from the historical AMD observations. The values below are medians across the
original per-process statistics, rather than pooled ticks.

| Local case / source | Throughput, ticks/s | p50, ms | p95, ms | p99, ms | Worst tick, ms |
|---|---:|---:|---:|---:|---:|
| 512 / ordinary control | 198.955255 | 4.888278 | 5.762039 | 8.005214 | 66.982908 |
| 512 / frozen source | 197.970127 | 4.949937 | 5.776238 | 6.961523 | 21.212234 |
| 512 / experiment | 199.621995 | 4.887274 | 5.619029 | 7.238993 | 24.589613 |
| 1024 / ordinary control | 52.861394 | 18.632609 | 20.796805 | 24.634131 | 85.479539 |
| 1024 / frozen source | 52.029678 | 18.945330 | 21.015600 | 26.584371 | 105.226698 |
| 1024 / experiment | 52.508660 | 18.808245 | 21.538297 | 24.387491 | 138.885384 |

At 512, the experiment retains 1.003351× ordinary-control throughput and has
0.904285× its p99. Against the frozen material source its throughput is
1.008344× and its p99 is **1.039858×**, so that local p99 comparison worsens.
At 1024, it retains 0.993327× control throughput and has 0.989988× control
p99; against frozen source the corresponding ratios are 1.009206× and
0.917362×. The original AMD failure is not reproduced by the frozen source
on this Intel host. The experiment's worst 1024 tick is also retained; removing
it would conceal an adverse observation. These facts prevent a local tail-closure
claim. There is no pooled favourable average across the two conditions.

All sources have identical setup/final tuples and counted work in each local
case. The ordinary runs contain no living or Nano cells, no epoch wrap, and no
new botanical certificate payload requirement. No implementation field was added,
so persistent native cells remain eight bytes. Per-process peak RSS is recorded
separately from the structural absence of new persistent allocation; it includes
allocator and process overhead and cannot establish native allocation savings.

## Botanical preservation and exactness

The complete original `botanical-forest-512x512` workload was executed for four
frozen and four candidate processes in two ABBA blocks, one worker, the original
32,768 ticks and unchanged 600-native-second budget. Every process completed,
with 47,847 botanical cells and matching scientific events, recipe, census and
visited work. The comparison is against frozen `6571`, not a fresh comparison
against historical botanical control `867b31`.

| Phase | Candidate / frozen throughput |
|---|---:|
| Active growth | 0.9958918712492696 |
| Complete window | 0.9959129278747490 |
| Non-wrap mature rest | 1.0326814269813880 |
| All mature rest | 1.0324877467163323 |
| Epoch-wrap mature rest | 1.0142068449611250 |

[The full preservation receipt](performance/local-forest-preservation.json)
retains each phase, repeat, p95, p99 and worst tick. It supports this local
forest's preservation, not all six original extents, the largest world, Windows,
all 31 species' performance, or the full predecessor acceleration matrix.

The complete existing trajectory matrix then ran with all three independent
literal oracles enabled: `CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE`,
`CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE`, and
`CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE`. All 80 processes completed
naturally. All **40 source comparisons, 60 worker comparisons, 2,700 literal
pairs and 27,400 trace pairs passed**, including the established 128/48/32 chunk
geometries and one/two/four/six requested worker populations. The report preserves
actual observed worker coverage and does not equate requested workers with
observed work. [The full report](performance/local-three-oracle-full.json)
records commands, build flags, source inventories, binaries and mismatch lists.
Diagnostic times are not used as performance claims.

Five additional normal native executables passed: mutation coverage (22,996
checks), certificate residency/allocation refusal (7,652 checks), Megaflora II
state (162,968 checks, eight-byte cells), Megaflora species (1,544 checks), and
Material Renaissance living rules (1,107 assertions). These reuse authenticated
normal objects from the candidate forest build. Their individual executable,
object and apparatus identities are retained in
[local-focused-native.json](performance/local-focused-native.json).

The local trajectories initially executed the complete dirty native snapshot
based on frozen `6571`. All 98 native input hashes were subsequently compared
against committed `d790`, with exact equality; this fact is recorded in
[local-native-identity.json](performance/local-native-identity.json).
The raw execution metadata has not been relabelled as a different source.
Native process outputs are retained as exact transcript strings and raw-output
identities. Large literal snapshots remain in the original local execution
workspace; this source record is not a hosted raw snapshot archive.

The first ASan+UBSan attempt compiled both sources successfully, then the unchanged
control process exited 1 because LeakSanitizer reported that this host uses ptrace.
The [original attempt](performance/local-sanitizer-original-attempt.json) and
[exact environment failure](performance/local-sanitizer-environment-failure.json)
are retained. An initial separate address/undefined replay with leak detection
disabled was interrupted by shared filesystem ENOSPC. Neither incomplete
execution is marked passed by this record.

## Source custody and completed bounded hosted observation

The GitHub API authored `c6ec40d9608d5dcac75b21d959b0288a495e746f` from parent
`6571`, with the same complete tree `c690e8667b27a50f8904c6e77215a1154f7e8827`
as local native commit `d790`. These are distinct commits with identical source
bytes. Local execution identity remains `d790`; hosted timing requests use the
reachable `c6ec40d` source. The exact protected transition record is
[kernel-boundary-source-admission.md](performance/kernel-boundary-source-admission.md).

The bounded hosted observer uses one standard `ubuntu-24.04` job. It freezes the
historical ordinary control, original material source and candidate independently;
uses the exact frozen native benchmark apparatus; records compiler, processor,
source inventories and executable hashes; checks the source-bound reduction
helper; and retains all 108 outcomes across 512/four-worker, 1024/four-worker and
512/one-worker conditions. Its twelve counterbalanced repeats preserve the
original windows and numeric thresholds. An incomplete population, work mismatch,
missing interval, incorrect percentile, wrong observed workers or changed source
is refused. Every result explicitly keeps full registered qualification and
physical owner acceptance false. No publication is part of that experiment.

The actual hosted observation completed on **AMD EPYC 9V74**, four logical
processors, GCC 13.3, run [47062397189](https://github.com/techrote/cybersand/actions/runs/47062397189),
attempt 1, job 144100872592. Its execution source is
`b75dfced6705b7db602bc5cd18392c8f8ecaf74f`, with candidate native source
`c6ec40d9608d5dcac75b21d959b0288a495e746f`. The local driver checkpoint
`13ed11486c7b8fee38310e1c91b711286c4254a6` and the hosted execution source
share tree `b9ee1355ee5d87c4dd5b10c11d9a110382ca6b29`; their commit
identities remain separate.

All 108 original processes and 13,824 measured tick intervals completed.
The actual downloaded [artifact 15698231003](https://github.com/techrote/cybersand/actions/runs/47062397189/artifacts/15698231003)
has 3,199,995 bytes and SHA-256
`82fd215ade511028670ccb2e197557fe58c8663bb73395acbf6be8e8383c2c68`.
All 624 declared members were verified, the source inventories were checked
against their exact Git commits, and the reducer was independently rerun over
the archived original observations. The raw intervals, execution record,
inventory and independent reread are retained under
[hosted-9v74](performance/hosted-9v74/independent-reduction.json).

| Hosted condition | Candidate / ordinary-control throughput | Candidate / ordinary-control p99 | Candidate / frozen-source throughput | Candidate / frozen-source p99 |
|---|---:|---:|---:|---:|
| 512×512, four workers | 0.9806006861 | 1.0041528930 | 1.0010152705 | 0.9888474165 |
| 1024×1024, four workers | 0.9710112989 | 1.0167057806 | 1.0025733884 | 0.9985975985 |
| 512×512, one worker | 0.9931963094 | 1.0018182494 | 1.0081851432 | 1.0050294240 |

Every numeric criterion in this bounded population passes, with equal physical
tuples and counted work. The frozen source's 512/four-worker p99 ratio against
the ordinary control is 1.0154780973: the original 7763 regression was not
reproduced on this 9V74. The one-worker candidate p99 against frozen source also
worsens slightly. Every individual p50, p95, p99 and worst tick remains in the
raw archive and committed rows. The existing reducer explicitly marks this as a
bounded experiment with full registered population and admission closure false.

Actual GCC 13 production disassembly also reduces the ordinary rule-dispatcher
prologue reservation by 320 bytes, from 792 to 472. The dispatcher symbol
changes from 47,494 to 37,021 bytes; the separate botanical helper is 9,291 bytes
with a 568-byte reservation. These are observations from the actual hosted
binaries in [gcc13-dispatch-machine-code.json](performance/hosted-9v74/gcc13-dispatch-machine-code.json).
They support the proposed code-generation mechanism but do not establish the
cause of the original 7763 tail failure.

## Completed original-host screen

The preregistered [host-screen protocol](performance/original-amd-host-screen-registration.md)
allowed exactly four further sequential standard GitHub-hosted allocations.
It accepted only the original `AMD EPYC 7763 64-Core Processor` model and
would execute the unchanged full counterbalanced experiment on the first match,
then stop regardless of the timing result. There was no custom runner routing,
alternative provider, result-based host selection or fifth allocation.

| Allocation | Actual processor | Workflow run | Disposition |
|---|---|---:|---|
| 1 | AMD EPYC 9V74 80-Core Processor | 47064593196 | Unsupported original-host population; timing skipped |
| 2 | AMD EPYC 9V45 96-Core Processor | 47065295241 | Unsupported original-host population; timing skipped |
| 3 | Intel Xeon 6975P-C | 47065586882 | Unsupported original-host population; timing skipped |
| 4 | Intel Xeon 6975P-C | 47065862522 | Unsupported original-host population; timing skipped |

All four actual archives, raw receipt identities, execution sources and ordered
local-to-hosted commit/tree mappings are retained in
[final-host-screen.json](performance/host-screen/final-host-screen.json) and
its adjacent individual receipts. The registered cap was reached, and zero
timing processes ran under that screen. This is an observed host-availability
limitation, not a passing original-AMD comparison.

An independent reviewer identified a missing consistency check between the
screen's pinned candidate and the separately consumed timing request. Before
allocation 2, the controller was tightened to validate that request through the
existing timing validator, compare its candidate to the preregistration, and
bind its bytes to execution HEAD and the receipt. Allocation 1 had skipped
timing on an unsupported CPU; no differently sourced timing preceded the fix.

## Additional exactness and diagnostic observations

The cache-disabled quick matrix completed 32 processes, 16 source comparisons,
16 worker comparisons, 864 literal pairs and 2,688 trace pairs, all passing.
The actual candidate is `c6ec40d`, control `6571`; the explicit
`CYBERSAND_DISABLE_BOTANICAL_NOOP_CACHE` mode and every source/build identity
are retained in [local-cache-disabled-quick.json](performance/local-cache-disabled-quick.json).

The separate completed sanitizer replay used the exact originally compiled
ASan+UBSan binaries with `ASAN_OPTIONS=detect_leaks=0`. All 32 processes,
16 source and 16 worker comparisons, 864 literal pairs and 2,688 trace pairs
passed. This establishes address and undefined-behaviour observations for that
local population. **Leak detection remains unqualified** in the ptrace
environment. The original default-environment failure, the first replay's
ENOSPC interruption, wrapper source/hash, binary identities and completed
replay remain separate in
[sanitizer-supplement-custody.json](performance/sanitizer-supplement-custody.json)
and [local-sanitizer-without-lsan-quick.json](performance/local-sanitizer-without-lsan-quick.json).

Eight additional local ABBA observations used the existing native work-profile
counters in an explicitly modified benchmark observer. All states and counted
work match, with zero botanical visits and zero epoch-clear cells. Median
execution-phase fractions are 96.234% for frozen source and 96.161% for the
candidate; prepare is approximately 1.62%/1.53% and merge approximately
2.00%/2.08%. The complete per-tick phase rows, worst samples, apparatus,
generator and build identities are retained under
[local-phase-profile](performance/local-phase-profile/report.json).
Worker job timers overlap; they are not summed as elapsed time or interpreted
as CPU utilization. These instrumented observations locate most elapsed time
in rule execution on the shared Intel host. They are not uninstrumented
production throughput or causal attribution for the original AMD result.

## Principal selection recommendation

Keep the kernel-boundary extraction as a separately qualified experiment.
Its literal-state preservation is well supported, and its generated ordinary
dispatcher frame is smaller under both tested GCC versions. Its local and
newer-AMD timing effects are modest and mixed; none of the executed populations
reproduces or resolves the original adverse EPYC 7763 result. Selecting this
experiment solely to claim tail closure would not follow the evidence.

The principal frozen source remains independently identifiable as
`58186571629d0eba0cd9616b14b04b60921c77a5`, tree
`ded21457c3c6dbdee19a1c0c52032825272bafb5`, with the established selected
native implementation retained. Its fresh full campaign is separate from all
supplementary results above. The historical `ordinary-material-tail` failure
remains HOLD pending an applicable adverse-host resolution or explicit owner
adjudication; no predecessor or experimental pass is transferred to that source.
