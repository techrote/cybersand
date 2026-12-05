# Bounded initial preparation receipts — 5 December 2026

Experimental / Draft / HOLD. Implementation
`c6871554b6811851c65556118ffb858076aea811`, tree
`f4423652108fdae8af074d1fae713abcda9b5c91`, follows the explicit exclusion of the
new occupied-bound cache. Native source and bridge inputs are byte-identical to
the exactly recovered `c0329c9` checkpoint. Recovered digest, material readback
and quarantine corrections remain intact.

## Measured problem and narrow change

The admission profile identifies repeated complete receipt serialization as a
dense admission cost. Initial synchronous native preparation uses only the
operation outcome and transaction before the continuation obtains a fresh full
status. It now opts into the native action's existing bounded-success response.
Compact preparation keeps its full capture for actual resource installation;
any explicit stop-after request keeps full evidence throughout. Native refusals
and partial commitment retain full current custody. The public continuation,
deferred return, final completion and quarantine observations are unchanged.

No new cache, delayed authority, resource bound, physical predicate, material
representation, worker policy or native binary change is introduced. The
mechanical specialist independently inspected those boundaries and found no
concrete failure, pending-state or compact counterexample. That inspection is a
source review, not physical acceptance.

## Actual-engine custody qualification

The [exact-source qualification record](native-prepare-custody-qualification.json)
contains four actual selected-Rapier programmes and their original independent
readers and adverse controls:

| Programme | Assertions |
|---|---:|
| New initial preparation custody | 1,176 |
| Original interrupted/partial/refused fast return | 855 |
| Original mutable receipt isolation | 1,971 |
| Original full/presentation observation | 1,507 |
| Total | 5,509 |

The new witness checks actual native and compact completion, exact material
partition, full externally returned custody, and an actual source mass change
that must refuse preparation without material, resource or clock advancement.
Restoring that source permits a fresh successful retry. Six altered-evidence
controls are independently rejected, including missing capture, abbreviated
external custody, absent compact physical readback and concealed refusal.
The original interrupted-transfer witness retains its known four-atom prefix,
stale cursor refusal, actual-resource failure, repair and exact completion.

The full-refusal claim applies to ordinary returned native refusals and known
partial commitment. The pre-existing native C++ catch handlers record failure
and return `m5_exception_committed_state_retained` without reconstructing a full
dictionary. That behavior is unchanged on both sides. This witness exercises
an actual source mass mismatch; it does not inject allocation failure or a C++
exception, and establishes no new exception-recovery guarantee.

The initial local report printer encountered a Python type error after three
successful programmes when applying `len()` to an integer control count. The
original logs and process receipts were retained and reread; only the remaining
programme was executed on resumption. No failed physics result was rewritten.

## Matched admission measurement

The [full local matched record](native-prepare-receipt-owner-abba.json) retains
16 processes, 92,960 passing assertions, every raw-log digest, per-process timing
quantile, memory observation and sampled semantic trace. There are four
predefined alternating AB/BA pairs for each of the dense and multiple-parent
profiles, with one configured and observed Wave worker. Native runtime, selected
Rapier, Godot, benchmark and executed application sources match across each
pair, apart from the owned-session preparation change. Every sampled material
and motion trace agrees. The owned-session source is restored exactly after the
baseline overlays.

| Workload and metric | Median paired change | Improved pairs |
|---|---:|---:|
| Dense whole-admission p50 | −24.31% | 4/4 |
| Dense whole-admission p99 | −49.96% | 4/4 |
| Multiple-parent whole-admission p50 | −4.43% | 4/4 |
| Multiple-parent whole-admission p99 | −8.35% | 3/4 |

The dense prepare-stage median falls from 4.573 to 1.506 ms. Dense candidate
whole-admission p50 ranges from 17.005 to 18.134 ms, and its largest admission is
31.956 ms. The 8 ms indivisible-operation objective is not met. These percentages
are medians of paired per-process quantile ratios, not ratios of pooled samples.

Adverse results remain: dense loaded-owner p50 is 3.32% higher (three of four
pairs), and loaded-owner p99 is 0.94% higher (two of four). The implemented change
targets admission serialization; this experiment does not establish general
owner throughput or tail-latency closure. The separate earlier occupied-bound
cache experiment, its adverse tails and its exclusion remain unchanged.

## Runtime and limits

Both sides use the same recovered exploratory GCC 14.2 native runtime:
`7822c45b7b478cd401650335f5d3135c157a2db26852cfddd00c04a22826f9ef`.
The selected Godot 4.7 distribution is
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`,
and selected Rapier is
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
The original native build source is equivalent through the restored candidate;
this receipt does not relabel the runtime as a newly pinned build.

Other specialists paused engines and builds for the 78-second matched run;
exclusive host CPU ownership is not established. This two-profile local check
does not replace the fixed 168-process/84-pair/28-stratum campaign against #924,
pinned Linux/Windows source qualification, all original physical trajectories,
graphical owner-machine measurements, portable extraction or owner acceptance.
