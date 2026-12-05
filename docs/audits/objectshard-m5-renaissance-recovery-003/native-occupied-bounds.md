# Native occupied-bound recovery and qualification — 5 December 2026

Experimental / Draft / HOLD. This increment descends from the exactly recovered
principal checkpoint `c0329c9ec20f581d5de25a7a005194708f15d7d9`.
The retained, previously untracked `native/bench/object_shard_motion_readback.cpp`
is recovered byte for byte. Its implementation is supplemented by a new exact
occupied-bound cache; this optimization is new engineering, not claimed original
source recovery.

This experiment was [explicitly excluded from the evaluator](native-occupied-bounds-exclusion.json)
after repeated whole-owner observations failed to establish a useful benefit.
The implementation described below remains reachable historical evidence.

The previous motion-domain query repeatedly scanned every occupied carrier.
`Shard::local_occupied_bounds()` now retains its exact enclosure until an actual
Empty/non-Empty occupancy transition. Preparation, direct partial-quarantine
debits and inventory disposal invalidate it too. Product and Cargo carriers
participate, even when no rigid geometry rebuild occurs. Every motion-domain
read still derives its reference and radii from the current mass properties;
mass, geometry, motion admission and contact predicates are unchanged. Empty
moved-from storage cannot expose a cache belonging to the transferred vectors.
The cache adds bounded per-Shard state and no cell bytes or allocation.

The [native qualification record](native-occupied-bounds-qualification.json)
contains 195,368 passing checks across all ten native ObjectShard suites and
12,246 passing new-fixture checks under ASan/UBSan. Its independent oracle reads
public material payloads, and checks Product-only boundary changes, Cargo mass
changes, refusals, partial commitment, fragment transfer, cancellation, disposal,
slot reuse, direct Shard/Registry moves and maximum admitted native extents.
An initial fixture setup incorrectly attempted Product/Cargo preparation; those
four failed assertions are retained in the record, followed by correction of the
fixture to obey the unchanged admission contract. Leak detection was disabled.

The [four-run ABBA microbenchmark](native-occupied-bounds-microbenchmark.json)
retains all raw samples and binary identities for GCC 14.2 `-O3 -DNDEBUG`.
For sixteen 4,096-cell storage envelopes and eight repeated domain queries, the
pooled median changes from 778,427 ns to 1,793 ns with unchanged occupancy, and
from 779,428.5 ns to 7,791 ns with one Product-boundary mutation per sample.
Every run's consumed motion-domain value agrees exactly. This measures only
the domain query; it does not establish whole-owner throughput, admission cost,
an 8 ms bound, Windows performance or physical owner-machine frame rate.

Both local compilation and measurements are exploratory hosted Linux execution.
Final integrated runtime, Windows and original physical comparison qualification
remain separately required. No historical scientific disposition is replaced.

## Actual-owner ABBA follow-up

The [actual-owner comparison](native-occupied-bounds-owner-abba.json) runs all
seven registered profiles, configured with one worker, in four ABBA phases.
All 28 selected-Rapier processes pass their original 68,152 assertions and the
separate raw numeric/population reader. All sampled material/motion traces agree
across every run. The baseline is recovered `c0329c9`; the candidate is
`697b6057f78da702e95197f0e04815b0210baf84`. Application scripts and benchmark
apparatus are identical. Both native binaries use exploratory GCC 14.2 and the
same Godot 4.7/selected Rapier bytes. The
[native build receipt](native-occupied-bounds-runtime.json) binds 149 native and
bridge inputs to candidate binary
`01694ce27bd8e249a496c4b41ab7915e26843c4350a3950eb02f4fe371d64e83`.

These are medians of the two per-process quantiles per side. Each run, adverse
tail, admission stage, memory observation and raw-log hash remains in the report.
The two other specialists paused engine/build work during the 65-second run;
this is not a guarantee of exclusive hosted CPU ownership.

| Loaded workload | Baseline p50 (µs) | Candidate p50 (µs) | Change |
|---|---:|---:|---:|
| Single cut | 1,969.0 | 1,975.0 | +0.30% |
| Same parent | 4,758.5 | 4,395.5 | −7.63% |
| Multiple parents | 4,424.5 | 4,207.5 | −4.91% |
| Mixed compact/native | 4,904.0 | 4,540.5 | −7.41% |
| Dense 4,096 claims | 8,928.5 | 8,810.0 | −1.33% |

Tails are mixed. Multiple-parent loaded p99 rises 87.0%, and dense whole-admission
p99 rises from 46.864 to 59.092 ms (+26.1%). Other owner p99 values improve in this
small local sample. The cache therefore has a measured scoped benefit, but these
observations establish neither a general tail-latency improvement nor admission
closure. They do not replace the 168-process/84-pair/28-stratum pinned comparison
against #924 or establish physical owner-machine FPS.

The rebuilt candidate also passes a [focused actual-engine replay](native-occupied-bounds-engine.json)
of synchronization snapshots (1,287 assertions), fast-return refusal/readback
(855), native material chemistry (25,018) and natural recut retirement/reuse
(541): 27,701 assertions total, with the original separate readers and adverse
evidence controls. The complete source inventory is unchanged before/after.
This confirms those specific native/selected-Rapier paths on the new binary;
it does not replace broader original physical comparisons or pinned final-head
platform qualification.

## Repeated tails and evaluator disposition

The [predefined six-pair follow-up](native-occupied-bounds-tail-replay.json)
repeats the dense and multiple-parent profiles, alternating AB/BA order with the
same two binaries. All 24 processes pass 139,440 assertions and the original
independent numeric/population reader; every sampled semantic trace agrees.
No original negative observation is replaced by this follow-up.

| Workload and metric | Median paired change | Candidate larger |
|---|---:|---:|
| Dense loaded p50 | −0.17% | 3/6 pairs |
| Dense loaded p99 | +4.86% | 4/6 pairs |
| Dense admission p50 | +6.95% | 5/6 pairs |
| Multiple-parent loaded p50 | +1.14% | 4/6 pairs |
| Multiple-parent loaded p99 | +23.36% | 4/6 pairs |
| Multiple-parent admission p50 | −2.68% | 0/6 pairs |

These observations do not establish a causal cache regression, but they do not
justify admitting this new optimization into the first evaluator. The principal
therefore selected exclusion of the occupied-bound cache while preserving its
reachable source, independent fixture, benchmark and adverse evidence. The
original recovered payload-digest optimizations remain separate and unchanged.
The fixture gate returns to the original nine native ObjectShard suites.

The [temporary admission profile](native-admission-profile.json) passes another
23,240 assertions across four actual-engine processes. It records nested timing
events and exact source restoration. Dense whole admission medians are 22.6 and
23.0 ms: the initial full continuation status alone costs approximately 2.94–3.03
ms, followed by the separately required final full-custody read at 3.30–3.47 ms.
These inclusive nested totals must not be summed with their parent scopes.
Instrumentation measures attribution; it is not a new throughput comparison.
The source exposes an existing bounded successful intermediate receipt, making
unnecessary initial full serialization a narrow follow-up candidate. Refused,
partial, explicit-frontier and externally returned custody remain mandatory.
