# Destruction performance and observation scopes

Date: 2026-12-05. Disposition: Experimental / Draft/HOLD.

## Final executed checkpoint I

The final executable source is `caee385d5dc09e1f193d3db97b12d32a08be118b`,
tree `a710810202326a855600dac39127351d6a0c9d41`, campaign
[47485245231](https://github.com/techrote/cybersand/actions/runs/47485245231).
Both actual-engine jobs completed successfully: Linux 145565269422 and Windows
145566571771. Every number in this section is from the original I artifact,
separately from the retained G observations below. Independent raw positive replay and
runtime hashes are recorded in
[native-evidence/checkpoint-i-native-actual-engine-readback.json](native-evidence/checkpoint-i-native-actual-engine-readback.json).
The source, fixtures and native algorithms did not change between G and I;
qualification-reader corrections do not establish a simulation speedup.
Specialist B independently checked all 66 displayed I timing rows against both
original reductions, including sample sets and rounding. Original I hosted
adverse executions are retained separately from local positive-only replay;
all controls were also independently rerun against the unchanged native/runtime/
fixture/oracle source at G. Rebuilt artifact identities remain separately bound.

### Sustained 4,096-cell population

Both platforms retain sixteen ordinary full bodies, complete sixteen canonical
256-cell transfers, and reach **4,096 simultaneously active native claims**.
There are 368 loaded intervals, 868,352 direct active-cell payload observations,
315,392 relocations and 86,016 peer contacts. All 4,096 cells deposit into the
actual native World, with zero revoked or remaining claims and exact retained
full/native inventories. The minimum population at a loaded interval's entry
is 64; the mean is 2,359.65. Twenty-five original hosted adverse evidence controls
pass per platform. The research limit remains 4,096 claims and 256 cells per
transfer; ordinary coherent limits are unchanged.

Four native workers are requested; actual participating workers range from 1–4
on Linux and 3–4 on Windows. Every interval completes four mechanical segments
and exactly one native semantic interval of 1/60 second.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: Whole synchronous admission | 16 | 59.139 ms | 95.346 ms | 95.346 ms | 95.346 ms |
| Linux: Loaded owner interval | 368 | 19.741 ms | 22.223 ms | 23.143 ms | 23.481 ms |
| Linux: Native World tick (nested) | 368 | 0.525 ms | 1.048 ms | 1.151 ms | 2.274 ms |
| Linux: Native motion (nested) | 368 | 0.634 ms | 1.070 ms | 1.199 ms | 1.256 ms |
| Linux: Native publication (nested) | 368 | 0.204 ms | 0.422 ms | 0.477 ms | 0.696 ms |
| Linux: Separate exhaustive diagnostics | 368 | 49.447 ms | 132.680 ms | 185.180 ms | 194.883 ms |
| Linux: cold compact-frontier query | 31 | 0.102 ms | 0.216 ms | 0.220 ms | 0.220 ms |
| Windows: Whole synchronous admission | 16 | 65.458 ms | 101.842 ms | 101.842 ms | 101.842 ms |
| Windows: Loaded owner interval | 368 | 17.371 ms | 19.957 ms | 20.583 ms | 27.555 ms |
| Windows: Native World tick (nested) | 368 | 0.472 ms | 0.548 ms | 0.591 ms | 0.600 ms |
| Windows: Native motion (nested) | 368 | 0.709 ms | 1.308 ms | 1.490 ms | 1.671 ms |
| Windows: Native publication (nested) | 368 | 0.152 ms | 0.297 ms | 0.322 ms | 0.367 ms |
| Windows: Separate exhaustive diagnostics | 368 | 64.501 ms | 145.771 ms | 222.245 ms | 232.441 ms |
| Windows: cold compact-frontier query | 31 | 0.029 ms | 0.035 ms | 0.038 ms | 0.038 ms |


Native tick, motion and publication are nested within the owner interval. The
cold query is nested within separate raw diagnostics. Neither nested durations
nor their percentiles may be added to their containing scopes. The exhaustive
diagnostics store complete raw observations; their cost is not measured GUI or
rendering cost.

The 368 owner calls total 7289.365 ms on Linux and
6388.787 ms on Windows: respectively
50.48 and 57.60 intervals per measured owner second.
Those rates exclude diagnostics, rendering and other process work. They are not
rendered frame rates or owner-hardware performance claims.

The active-population grouping uses the actual population before each owner
call. Each row is part of the same settling trajectory, not a matched constant
population benchmark. Consequently it does not isolate scaling cost.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: 4096 active | 56 | 19.624 ms | 22.043 ms | 22.615 ms | 22.615 ms |
| Linux: 1024–4095 active | 237 | 20.044 ms | 22.387 ms | 23.226 ms | 23.481 ms |
| Linux: 256–1023 active | 60 | 19.218 ms | 21.450 ms | 22.257 ms | 22.257 ms |
| Linux: 1–255 active | 15 | 18.943 ms | 21.096 ms | 21.096 ms | 21.096 ms |
| Windows: 4096 active | 56 | 18.341 ms | 20.223 ms | 20.583 ms | 20.583 ms |
| Windows: 1024–4095 active | 237 | 17.794 ms | 19.957 ms | 21.001 ms | 27.555 ms |
| Windows: 256–1023 active | 60 | 15.409 ms | 16.310 ms | 17.269 ms | 17.269 ms |
| Windows: 1–255 active | 15 | 14.080 ms | 14.700 ms | 14.700 ms | 14.700 ms |


### Admission and remaining coordination

These six native bridge operations are sequential and nested within each whole
admission. The remainder is computed for each transition from its whole duration
minus the sum of its six actual bridge durations. It includes scene geometry
and orchestration that this specimen does not separate further.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: prepare | 16 | 6.134 ms | 9.097 ms | 9.097 ms | 9.097 ms |
| Linux: frozen | 16 | 5.517 ms | 8.740 ms | 8.740 ms | 8.740 ms |
| Linux: reserve_placement | 16 | 5.289 ms | 6.795 ms | 6.795 ms | 6.795 ms |
| Linux: commit_placement | 16 | 4.545 ms | 5.128 ms | 5.128 ms | 5.128 ms |
| Linux: geometry | 16 | 4.487 ms | 6.318 ms | 6.318 ms | 6.318 ms |
| Linux: terrain | 16 | 4.187 ms | 6.813 ms | 6.813 ms | 6.813 ms |
| Linux: outside six bridge calls | 16 | 28.714 ms | 52.751 ms | 52.751 ms | 52.751 ms |
| Windows: prepare | 16 | 7.509 ms | 12.010 ms | 12.010 ms | 12.010 ms |
| Windows: frozen | 16 | 6.195 ms | 10.252 ms | 10.252 ms | 10.252 ms |
| Windows: reserve_placement | 16 | 4.527 ms | 7.348 ms | 7.348 ms | 7.348 ms |
| Windows: commit_placement | 16 | 4.189 ms | 4.585 ms | 4.585 ms | 4.585 ms |
| Windows: geometry | 16 | 5.746 ms | 8.709 ms | 8.709 ms | 8.709 ms |
| Windows: terrain | 16 | 5.275 ms | 8.178 ms | 8.178 ms | 8.178 ms |
| Windows: outside six bridge calls | 16 | 31.966 ms | 52.058 ms | 52.058 ms | 52.058 ms |


Whole admissions and some indivisible operations still exceed the 8 ms Main
pump target. A budget check between operations does not bound a call already
executing. Reducing scene geometry, composition and coordination remains a
principal performance objective; these records do not identify one exclusive
cause for the unseparated remainder.

### Cold policy observation and presentation boundary

Each platform executes 31 cold queries at a twelve-loaded-interval cadence,
observing 128–4,096 active native claims. Every result contains exactly four
inactive compact slots and occupies 518–523 UTF-8 bytes; it does not copy native
claims or material payload populations. The independent oracle binds all
before/after claim tuples, material census, native physical hash and both
clocks. None changes. Active-compact policy evaluation has a separate specimen.

The laboratory coalesces presentation to 0.1 seconds but still obtains full M5
status and copies compact inventory/native motion even with timing and overlay
switches off. **Actual presentation and rendering cost is NOT_INSTRUMENTED.**
The bounded policy query does not constitute a lightweight presentation rewrite,
and exhaustive fixture diagnostic timings are not GUI measurements.

### Continuing mixed World and authoritative compact costs

The continuing mixed specimen retains sixteen full bodies, reaches two
material-owning compacts and eighteen simultaneous moving native cells, and
executes further cuts, retirement and acknowledged slot reuse. The loaded subset
requires published compact ownership plus moving native claims; it does not
require every compact to remain awake. Four mechanical segments and one requested
native worker are used; actual worker participation is not exported separately.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: all mixed intervals | 168 | 10.955 ms | 11.846 ms | 12.262 ms | 12.382 ms |
| Linux: mixed loaded subset | 157 | 10.986 ms | 11.856 ms | 12.262 ms | 12.382 ms |
| Windows: all mixed intervals | 168 | 11.854 ms | 12.421 ms | 13.544 ms | 13.829 ms |
| Windows: mixed loaded subset | 157 | 11.880 ms | 12.425 ms | 13.544 ms | 13.829 ms |


The following compact cases retain sixteen full bodies and two or four real,
material-owning compact resources in the same selected mechanical space. Their
loaded subset requires **at least one mechanically awake compact at entry**;
the slots retain their material after sleep. These cases request one native
worker without a separate participation series.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: 2 compact, separated, 1 segment(s) | 129 | 3.733 ms | 3.984 ms | 4.353 ms | 4.534 ms |
| Linux: 4 compact, separated, 4 segment(s) | 124 | 8.325 ms | 8.599 ms | 9.067 ms | 9.301 ms |
| Linux: 2 compact, contact, 4 segment(s) | 188 | 8.070 ms | 8.789 ms | 9.141 ms | 9.239 ms |
| Linux: 4 compact, contact, 4 segment(s) | 123 | 8.500 ms | 9.576 ms | 10.987 ms | 11.019 ms |
| Windows: 2 compact, separated, 1 segment(s) | 129 | 4.191 ms | 4.561 ms | 4.646 ms | 5.029 ms |
| Windows: 4 compact, separated, 4 segment(s) | 124 | 9.729 ms | 10.397 ms | 11.065 ms | 11.262 ms |
| Windows: 2 compact, contact, 4 segment(s) | 188 | 9.344 ms | 9.804 ms | 10.200 ms | 10.292 ms |
| Windows: 4 compact, contact, 4 segment(s) | 123 | 9.865 ms | 10.425 ms | 10.609 ms | 10.636 ms |


The next table uses all 360 intervals of the four-compact contact case, including
resting intervals. It is not the 123-interval loaded subset above. Backend step,
query flush, pose publication and native tick are nested owner measurements.
The complete evidence observer is outside that sequence. This workload exports
backend scopes; the 4,096-native-cell workload does not export them separately.


| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: whole owner sequence | 360 | 8.440 ms | 9.096 ms | 10.155 ms | 11.019 ms |
| Linux: Rapier step (nested) | 360 | 0.553 ms | 0.907 ms | 1.042 ms | 1.498 ms |
| Linux: query flush (nested) | 360 | 0.028 ms | 0.077 ms | 0.091 ms | 0.133 ms |
| Linux: pose publication (nested) | 360 | 0.040 ms | 0.049 ms | 0.057 ms | 0.068 ms |
| Linux: native tick (nested) | 360 | 0.156 ms | 0.236 ms | 0.317 ms | 0.379 ms |
| Linux: separate evidence observer | 360 | 2.417 ms | 2.538 ms | 2.984 ms | 3.691 ms |
| Windows: whole owner sequence | 360 | 9.752 ms | 10.287 ms | 10.609 ms | 10.754 ms |
| Windows: Rapier step (nested) | 360 | 0.324 ms | 0.540 ms | 0.601 ms | 0.838 ms |
| Windows: query flush (nested) | 360 | 0.030 ms | 0.140 ms | 0.155 ms | 0.247 ms |
| Windows: pose publication (nested) | 360 | 0.050 ms | 0.059 ms | 0.072 ms | 0.129 ms |
| Windows: native tick (nested) | 360 | 0.147 ms | 0.205 ms | 0.326 ms | 0.382 ms |
| Windows: separate evidence observer | 360 | 2.857 ms | 3.119 ms | 3.296 ms | 4.530 ms |


### Small bounded queue controls

The queued requests transfer nine-cell islands through individually attributed,
sequential transactions and the existing single committed holder. There is no
native or mechanical advancement during admission. Earlier successes remain
committed after a later capacity refusal; each case subsequently executes twelve
shared intervals. These are continuation controls, not a sustained queue
throughput benchmark. Twenty-three adverse controls pass per platform.


| Platform / case | Accepted / refused | Pump samples | Pump p50 / p95 / p99 / worst | Worst indivisible stage |
|---|---:|---:|---|---:|
| Linux: four-distinct | 4 / 0 | 4 | 8.712 / 10.493 / 10.493 / 10.493 ms | 3.708 ms |
| Linux: stale-capture | 0 / 1 | 1 | 0.124 / 0.124 / 0.124 / 0.124 ms | 0.094 ms |
| Linux: capacity-after-success | 2 / 1 | 13 | 1.501 / 2.300 / 2.300 / 2.300 ms | 2.231 ms |
| Windows: four-distinct | 4 / 0 | 5 | 8.251 / 8.793 / 8.793 / 8.793 ms | 4.318 ms |
| Windows: stale-capture | 0 / 1 | 1 | 0.132 / 0.132 / 0.132 / 0.132 ms | 0.092 ms |
| Windows: capacity-after-success | 2 / 1 | 13 | 1.987 / 2.594 / 2.594 / 2.594 ms | 2.501 ms |


Even where each stage is under 8 ms, a pump can overrun its 8 ms target because
the budget is checked between stages. Cross-thread queue wait, rendering,
process RSS and isolated allocation costs are not measured by this control.

### Memory scope and unresolved admission


Godot static allocator observations range from
195,488,343 to 602,961,519 bytes on Linux and
195,602,475 to 603,075,855 bytes on Windows. They include accumulated
qualification data and are **not process RSS, isolated debris memory or
production application memory**. After deposition, the sparse storage lower
bound is 362,472/360,448 bytes on Linux/Windows; retained reusable
container capacity is included, allocator/node overhead is excluded.

Unmeasured dimensions include real GUI/rendering cost, full process RSS,
allocation attribution, cross-thread queue wait and a complete worker/segment
matrix. Native populations above 4,096 and authoritative compact populations
above four remain unqualified. Hosted runs do not establish physical owner
acceptance. G's higher Windows timings below are retained; different hosted
samples do not establish a controlled speedup or regression.

## Retained checkpoint G measurements and source

This record describes executed checkpoint G, source
`25fbf19673ca2e0e00408bf05c2093465462025d`, tree
`558b13c31d8309c6feeff1636146e8df98634103`, campaign
[47482379105](https://github.com/techrote/cybersand/actions/runs/47482379105).
The Linux job was 145556085491; Windows was 145557733970.

Both original engine jobs failed only the representation-policy reader's
missing-`debris` assumption before any native lane existed. That original
failure remains recorded. The native population, contact and loaded masonry
processes and their independent reductions passed on both platforms. These
scoped results do not relabel the whole G campaign as passed. H is a fresh
successor with a narrow reader correction and owner-guide changes. I adds
explicit UTF-8 decoding to the qualification harness after independent readback
identified diagnostic-only Windows summary differences. Native code, runtime
scripts and fixtures are unchanged across G, H and I. Fresh I execution and its separate measurements are recorded above. The G
failure remains unchanged.

The population specimen retains sixteen full coherent bodies and performs
sixteen actual canonical transfers of 256 RedBrick cells. It reaches 4,096
simultaneously active native claims without increasing an ordinary coherent
limit or the pre-existing 4,096-claim research bound. Both platforms record:

- 368 loaded intervals and 868,352 direct active-cell payload observations.
- 315,392 relocations and 86,016 peer contact events.
- All 4,096 native cells deposited, with zero revoked or remaining claims.
- Exact retained full/native material inventories throughout.
- Twenty-five independent adverse evidence controls.

Four native workers were requested. Linux observed 2–4 participating workers;
Windows observed 3–4. Every measured owner interval used four mechanical
segments and one completed native interval of 1/60 second. This is one explicit
workload, not an exhaustive worker/segment/body-count matrix.

## Loaded interval and complete admission measurements

### Linux

| Scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Whole synchronous admission | 16 | 53.233 ms | 75.140 ms | 75.140 ms | 75.140 ms |
| Loaded owner interval | 368 | 17.131 ms | 19.747 ms | 22.718 ms | 30.497 ms |
| Native World tick (nested) | 368 | 0.418 ms | 0.485 ms | 0.563 ms | 1.196 ms |
| Native motion (nested) | 368 | 0.810 ms | 1.318 ms | 1.452 ms | 1.750 ms |
| Native publication (nested) | 368 | 0.143 ms | 0.244 ms | 0.293 ms | 0.405 ms |
| Separate exhaustive diagnostics | 368 | 43.230 ms | 116.907 ms | 145.049 ms | 151.757 ms |
| Cold compact-frontier query | 31 | 0.046 ms | 0.101 ms | 0.106 ms | 0.106 ms |

### Windows

| Scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Whole synchronous admission | 16 | 96.748 ms | 130.620 ms | 130.620 ms | 130.620 ms |
| Loaded owner interval | 368 | 22.666 ms | 26.426 ms | 31.364 ms | 36.545 ms |
| Native World tick (nested) | 368 | 0.563 ms | 0.714 ms | 1.737 ms | 9.298 ms |
| Native motion (nested) | 368 | 0.734 ms | 1.277 ms | 1.514 ms | 1.996 ms |
| Native publication (nested) | 368 | 0.207 ms | 0.380 ms | 0.422 ms | 0.487 ms |
| Separate exhaustive diagnostics | 368 | 91.021 ms | 229.959 ms | 314.398 ms | 320.026 ms |
| Cold compact-frontier query | 31 | 0.083 ms | 0.090 ms | 0.104 ms | 0.104 ms |

Native tick, motion and publication timings are nested within the owner
interval. The cold query is nested within separate exhaustive diagnostics.
None of these nested timings should be added to its enclosing duration.
Diagnostics include complete raw payload/census observations and, every twelve
intervals, extra before/after witnesses. They are optional qualification work,
not an unavoidable simulation or rendering cost.

Across the summed measured owner calls, Linux completed
58.11 intervals/second and Windows
43.95. These exclude diagnostics,
rendering and other process work; they are not rendered application frame rates.
The Windows native-tick worst value is retained rather than discarded as an
outlier. Hosted timings do not establish owner-hardware throughput or a
controlled cross-checkpoint speedup.

### Linux admission operations

The six native operations are sequential calls contained within the complete
admission measurement.

| Admission operation (16 samples each) | p50 | p95 | p99 / worst |
|---|---:|---:|---:|
| commit_placement | 3.640 ms | 4.212 ms | 4.212 / 4.212 ms |
| frozen | 5.833 ms | 9.166 ms | 9.166 / 9.166 ms |
| geometry | 3.797 ms | 5.295 ms | 5.295 / 5.295 ms |
| prepare | 5.370 ms | 7.445 ms | 7.445 / 7.445 ms |
| reserve_placement | 3.725 ms | 4.780 ms | 4.780 / 4.780 ms |
| terrain | 3.558 ms | 5.389 ms | 5.389 / 5.389 ms |
| Remaining scene geometry / orchestration (unseparated) | 26.528 ms | 39.340 ms | 39.340 / 39.340 ms |

### Windows admission operations

| Admission operation (16 samples each) | p50 | p95 | p99 / worst |
|---|---:|---:|---:|
| commit_placement | 5.921 ms | 8.444 ms | 8.444 / 8.444 ms |
| frozen | 8.321 ms | 12.723 ms | 12.723 / 12.723 ms |
| geometry | 7.826 ms | 10.903 ms | 10.903 / 10.903 ms |
| prepare | 11.583 ms | 21.156 ms | 21.156 / 21.156 ms |
| reserve_placement | 7.119 ms | 9.735 ms | 9.735 / 9.735 ms |
| terrain | 8.734 ms | 11.257 ms | 11.257 / 11.257 ms |
| Remaining scene geometry / orchestration (unseparated) | 48.369 ms | 64.616 ms | 64.616 / 64.616 ms |

The remainder subtracts the actual sum of those six calls from the actual whole
admission duration for each transition. It includes scene geometry,
synchronization and orchestration that this specimen does not separate further.
Percentiles are not additive.

Complete admissions still exceed the 8 ms Main pump budget. Several individual
operations also exceed it. Checking a budget between these operations does not
bound a call that is already executing. Further profiling must cover actual
backend work, geometry, occupancy composition and owner coordination before
attributing the remaining duration to a single cause.

## Bounded detached policy observation

The cold query executed 31 times per platform at a twelve-loaded-interval
cadence, over 128–4,096 active native claims. Every response describes exactly
four inactive compact slots, with sixteen full resources still admitted. Its
serialized response was 518–523 UTF-8 bytes. It copied no native claim or
material payload population.

The independent reader recomputes a separate claim SHA256 from actual direct
cell observations and checks exact before/after native and mechanical clocks,
material census, retained payload summaries, claim tuples and World physical
hash. All remain unchanged. The query grants no material or retirement
authority; any later transition still uses a fresh owner-validated operation.

These measurements qualify this small detached observation under loaded native
activity. They do not measure active-compact policy evaluation, which has its
own specimen, or equate the query with exhaustive diagnostics that return much
more information.

The cold query currently serves policy observation. The destruction laboratory
coalesces presentation to a 0.1-second cadence, but its presentation path still
calls the full M5 status method and copies compact inventory and native motion
for the census/overlay even when timing and overlay switches are off. This is
not a complete lightweight presentation rewrite. Actual presentation and
rendering costs are **NOT_INSTRUMENTED**. The fixture's exhaustive diagnostic
timings must not be substituted for GUI costs. A smaller presentation receipt,
less copying and direct measurement of the real GUI path remain admission work.

## Continuing mixed destruction

The G mixed specimen keeps sixteen full bodies and reaches two authoritative
compact resources plus eighteen simultaneous moving native cells. It executes
further cuts, conservative compact retirement, acknowledged slot reuse and
another native release in the same World. The loaded subset contains intervals
publishing both an authoritative compact resource and active native claims.
This does not mean every compact resource is awake throughout the subset.

| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: all completed intervals | 168 | 9.668 ms | 10.045 ms | 10.335 ms | 10.534 ms |
| Linux: mixed loaded subset | 157 | 9.677 ms | 10.047 ms | 10.335 ms | 10.534 ms |
| Windows: all completed intervals | 168 | 16.877 ms | 19.457 ms | 22.183 ms | 22.933 ms |
| Windows: mixed loaded subset | 157 | 17.048 ms | 19.617 ms | 22.183 ms | 22.933 ms |

These are whole owner intervals with four mechanical segments. They do not
isolate backend, rendering or owner-queue wait. Their exact event/material
ledger and twenty-eight adverse controls are separate from the timing values.
This fixture requests one native worker; it does not export a separate
participation series.

## Authoritative compact population and measured backend scopes

The compact cost fixture uses sixteen full bodies, two or four real
material-owning compact slots, and separated or contact-rich layouts. A compact
loaded interval is selected by at least one mechanically awake compact at
entry. The material-owning slots remain active after their resources sleep. Each case
preserves exact custody and has independently observed full, terrain and compact
contacts where its layout provides them. Thirteen adverse controls cover the
material, resource, timing and retirement evidence.
These compact cases request one native worker. Actual worker participation is
not separately exported by this cost fixture.

| Platform / compact case | Loaded samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: 2, separated, 1 segment | 129 | 3.321 ms | 3.522 ms | 4.529 ms | 5.042 ms |
| Linux: 4, separated, 4 segments | 124 | 7.213 ms | 7.440 ms | 7.761 ms | 7.763 ms |
| Linux: 2, contact, 4 segments | 188 | 7.006 ms | 7.336 ms | 7.599 ms | 8.292 ms |
| Linux: 4, contact, 4 segments | 123 | 7.243 ms | 7.596 ms | 7.649 ms | 7.649 ms |
| Windows: 2, separated, 1 segment | 129 | 6.188 ms | 8.344 ms | 11.465 ms | 13.724 ms |
| Windows: 4, separated, 4 segments | 124 | 14.320 ms | 19.881 ms | 24.383 ms | 31.146 ms |
| Windows: 2, contact, 4 segments | 188 | 13.383 ms | 15.975 ms | 18.152 ms | 22.252 ms |
| Windows: 4, contact, 4 segments | 123 | 14.733 ms | 20.077 ms | 25.843 ms | 26.939 ms |

The following disaggregation is the four-compact contact case with four
segments, across all 360 completed intervals, including resting intervals.
Its sample set is broader than the loaded subset above. Backend step, query
flush, pose publication and native tick are nested measurements; they must not
be added to their enclosing owner sequence. The complete evidence observer is
separate from that sequence.

| Platform / scope | Samples | p50 | p95 | p99 | Worst |
|---|---:|---:|---:|---:|---:|
| Linux: whole owner sequence | 360 | 7.199 ms | 7.553 ms | 7.649 ms | 7.831 ms |
| Linux: Rapier space step (nested) | 360 | 0.206 ms | 0.423 ms | 0.455 ms | 0.618 ms |
| Linux: query flush (nested) | 360 | 0.019 ms | 0.067 ms | 0.074 ms | 0.104 ms |
| Linux: pose publication (nested) | 360 | 0.032 ms | 0.037 ms | 0.048 ms | 0.060 ms |
| Linux: native tick (nested) | 360 | 0.181 ms | 0.237 ms | 0.353 ms | 0.418 ms |
| Linux: separate full evidence observer | 360 | 2.034 ms | 2.139 ms | 2.276 ms | 5.351 ms |
| Windows: whole owner sequence | 360 | 14.750 ms | 18.422 ms | 25.506 ms | 26.939 ms |
| Windows: Rapier space step (nested) | 360 | 0.704 ms | 1.554 ms | 6.054 ms | 6.703 ms |
| Windows: query flush (nested) | 360 | 0.083 ms | 0.352 ms | 0.402 ms | 0.843 ms |
| Windows: pose publication (nested) | 360 | 0.098 ms | 0.133 ms | 0.232 ms | 0.479 ms |
| Windows: native tick (nested) | 360 | 0.212 ms | 0.329 ms | 0.429 ms | 1.424 ms |
| Windows: separate full evidence observer | 360 | 4.860 ms | 5.911 ms | 7.473 ms | 8.833 ms |

This is actual same-owner selected-backend work. It does not qualify a larger
compact budget, a hardware-calibrated mechanics law, or a cross-platform
speedup. The native 4,096-cell specimen does not separately export backend
step/query timings; those dimensions remain unseparated for that workload.

## Bounded queue observations

The queue cases perform individually attributed sequential transactions using
the existing single committed holder. They advance no native tick or mechanical
step during admission, retain earlier successful outcomes after a later capacity
refusal, and then execute twelve shared intervals per case. The queue itself
owns zero matter. Twenty-three adverse controls preserve these distinctions.
Their transferred islands contain nine cells; the 256-cell admission results
above are a separate workload. One native worker is requested, without a
separate participation series in this queue control.

| Platform / case | Accepted / refused requests | Pump samples | Pump p50 / p95 / p99 / worst | Worst indivisible stage |
|---|---:|---:|---|---:|
| Linux: four distinct | 4 / 0 | 4 | 8.141 ms / 9.634 ms / 9.634 ms / 9.634 ms | 3.726 ms |
| Linux: stale capture | 0 / 1 | 1 | 0.107 ms / 0.107 ms / 0.107 ms / 0.107 ms | 0.068 ms |
| Linux: capacity after success | 2 / 1 | 13 | 1.461 ms / 2.193 ms / 2.193 ms / 2.193 ms | 2.136 ms |
| Windows: four distinct | 4 / 0 | 6 | 9.404 ms / 12.055 ms / 12.055 ms / 12.055 ms | 5.127 ms |
| Windows: stale capture | 0 / 1 | 1 | 0.190 ms / 0.190 ms / 0.190 ms / 0.190 ms | 0.140 ms |
| Windows: capacity after success | 2 / 1 | 13 | 2.330 ms / 3.299 ms / 3.299 ms / 3.299 ms | 3.168 ms |

A pump may exceed its 8 ms target even where every measured stage is shorter
than 8 ms: the budget is checked between indivisible operations. These records
explicitly do not guarantee an individual stage budget or atomic multi-holder
success. Enqueue work is observed separately, but cross-thread queue wait,
rendering, process RSS and allocation costs are not instrumented in this queue
control. Twelve continuation intervals establish correct resumption; they are
not a sustained queue-throughput benchmark.


## Memory and remaining admission work

Godot static allocator observations ranged from 195,488,343
to 602,961,503 bytes on Linux and from
195,602,475 to 603,076,147
bytes on Windows. They include accumulated qualification data. They are not
process RSS, isolated debris memory, or production application memory.

After all claims deposited, the native sparse-storage lower bound was
362,472 bytes on Linux and
360,448 on Windows. Retained container capacity
and hash-table buckets remain reusable. Allocator/node overhead is excluded;
the lower bound is not a complete memory measurement.

Remaining performance admission needs include bounded indivisible transition
costs, more local geometry/occupancy work, meaningful owner-hardware assessment,
and separately measured presentation. Larger native or authoritative compact
budgets and broad worker/segment sweeps remain unqualified. No population
constant was raised to obtain this result.
