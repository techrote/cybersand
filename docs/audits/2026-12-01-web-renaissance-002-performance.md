---
title: WEB-RENAISSANCE-002 first source-bound browser cost measurements
status: Current
document-kind: evidence
scope: Hosted browser costs at e3b76fd and paired observer qualification at deb9c71c; no owner-hardware acceptance
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../operations/documentation-maintenance.md, 2026-11-30-web-renaissance/runtime-delivery-dd352.json]
---

# WEB-RENAISSANCE-002 first source-bound browser cost measurements

This historical evidence record characterizes the first successor runtime. It does
not promote a browser profile, change native simulation laws, or replace the
predecessor's original failures. The candidate remains **Draft/HOLD**.

## Source and measurement scope

[GitHub Actions run 46540432743](https://github.com/techrote/cybersand/actions/runs/46540432743)
built application source
[`e3b76fd4a500c9671946823a6c67f74bd314b685`](https://github.com/techrote/cybersand/commit/e3b76fd4a500c9671946823a6c67f74bd314b685).
It contains the monotonic browser observer and synchronous-owner timing counters.
It precedes the later browser-shell/focus repair and dedicated equal-work
performance route. These observations cannot qualify those later changes.

The four core routes passed their existing checks. The table below uses each
original report's `running-start` and `running-progression` snapshots and
`running_measurement`. The workload is an ordinarily painted 512-world with fixed
native quanta, no physical actor, and the visible Responsive pacing limit of two
physics steps per rendered callback.

Chromium ran on hosted Linux with SwiftShader. Firefox ran on hosted Windows with
Microsoft Basic Render Driver. Both browser reports advertise four logical
processors. They are independent hosted executions, not controlled repeated trials
on the owner's Ryzen/TITAN system. Native tick costs, generated work, rendering,
browser scheduling and runner load must not be conflated.

## Observed rates and bounded timing

| Hosted route | Observation window | Native ticks | Process callbacks | Native ticks/s | Process callbacks/s | RAF median |
|---|---:|---:|---:|---:|---:|---:|
| Chromium compatibility | 6.733 s | 48 | 24 | 7.129 | 3.564 | 283.32 ms |
| Chromium threaded | 7.529 s | 36 | 18 | 4.782 | 2.391 | 416.65 ms |
| Firefox compatibility | 5.413 s | 138 | 69 | 25.493 | 12.747 | 78.56 ms |
| Firefox threaded | 5.352 s | 140 | 70 | 26.160 | 13.080 | 78.48 ms |

All four samples execute **two native ticks per process callback**. This is evidence
of the visible pacing limit operating under load, not evidence that the native
simulation itself has a two-tick throughput ceiling. Callback rates are not display
scanout rates.

The new counters permit a more useful separation than a single last-tick sample:

| Hosted route | Complete owner turns, total / mean | Owner timed sections / wall window | Main process, total / mean | Last native tick | Last upload submission |
|---|---:|---:|---:|---:|---:|
| Chromium compatibility | 331.710 / 6.911 ms | 4.93% | 38.285 / 1.595 ms | 1.915 ms | 0.380 ms |
| Chromium threaded | 452.526 / 12.570 ms | 6.01% | 20.988 / 1.166 ms | 2.835 ms | 0.274 ms |
| Firefox compatibility | 3813.760 / 27.636 ms | 70.45% | 142.900 / 2.071 ms | 11.720 ms | 1.000 ms |
| Firefox threaded | 3443.767 / 24.598 ms | 64.35% | 160.697 / 2.296 ms | 9.400 ms | 1.060 ms |

Owner timing covers the complete synchronous owner turn, including command
handling, the admitted native tick and immutable publication. It excludes Main's
Rapier work and rendering. Main process timing excludes physics callbacks and
browser rendering. These are elapsed times around host call sections, including
any waiting or preemption, **not sampled CPU utilization**. The total counters
cover completed sections between observer snapshots; last-value fields can have
different ages. They must not be summed into an exact frame budget.

Every final material submission reports 524,288 bytes. The last upload is CPU-side
submission, not a GPU completion fence. Final native task counts are ten jobs;
compatibility reports capacity one/no parallel phases, while threaded reports
capacity four/four parallel phases. The ordinary core observer did not collect
distinct task-claimant telemetry. Its empty participation dictionary is not a
measurement of zero active workers.

**Inference:** reducing native tick cost alone would leave most of the observed
Chromium delay unexplained. The residual includes uninstrumented physics/frame
work, rendering, browser scheduling and idle time; this record does not assign it
entirely to the GPU. Firefox's much larger owner section makes publication and
native-owner work higher-value profiling candidates there. A last native tick is
not representative of the whole owner section.

## Monotonic observation and observer overhead

| Hosted route | Engine delta accumulated in window | Completed observations | Mean wall interval | Mean completed observer cost | Observer timing / wall window |
|---|---:|---:|---:|---:|---:|
| Chromium compatibility | 801.017 ms | 12 | 561.114 ms | 10.862 ms | 1.94% |
| Chromium threaded | 601.411 ms | 9 | 836.537 ms | 13.692 ms | 1.64% |
| Firefox compatibility | 2302.887 ms | 10 | 541.320 ms | 39.046 ms | 7.21% |
| Firefox threaded | 2326.540 ms | 10 | 535.168 ms | 40.598 ms | 7.59% |

The observer now runs on the first available callback after its 500 ms monotonic
deadline. It does not wait for capped engine process delta to accumulate half a
second. Chromium threaded therefore publishes approximately every 837 ms while
only about 601 ms of engine delta accumulates over the entire 7.529-second window.
This directly demonstrates the corrected observation clock contract.

Observer cost includes serialization, JavaScript publication and the test-mode
control tree. It measures the previous completed observation when reported; the
table differences use completed cumulative counters. The core harness enables
that extra control metadata, while ordinary player sessions do not. The relatively
large Firefox observer cost is an instrumentation optimization candidate, not a
claim that ordinary UI input takes 40 ms.

The successor's integrated Chromium advanced-tools route also completed 40 checks
in 493.977 seconds at this same source, under the original 20-minute route budget.
Its original report places bounded offline-Art focus at 429.831 s, zero-write
preview at 450.277 s and approved staging at 462.788 s. There is no Art preview
scheduling change in this runtime. The corrected observation cadence is a relevant
changed mechanism, but this single hosted replay does not isolate its complete
causal contribution. It does not erase the predecessor timeout.

These are improved observation acknowledgments. They are not physical paint
latency or scanout measurements. The core brush-to-observed-revision values include
ordinary browser input delivery and harness scheduling; no input-latency speedup
is claimed.

## Threading, memory and next experiments

The threaded samples report eight running Emscripten pthread records and twenty-four
unused prewarmed records. That is not 32 active native simulation workers and does
not establish simultaneous occupancy. Native configured capacity is four.

Allocated WASM linear capacity is 250,085,376 bytes for compatibility and
300,154,880 bytes for threaded in these samples. Neither value is live application
allocation, process RSS, nor a leak measurement. This ordinary 512-world sample
says nothing new about the predecessor's dense-2048 limit; its roughly 1.595-second
native turns and approximately 860 MB capacity remain retained historical evidence.

The admitted next apparatus compares fresh private reference Worlds at equal
completed work: 480/960 sides, ten warmup and 120 measured native ticks, explicit
worker requests 1/2/4/6/Auto for threaded and one for compatibility. It retains raw
native samples, original terminal hashes, actual task claimants and separate
export/hash cost, without changing the player's World or global worker preference.
Until source-matched results arrive, the default pool remains unchanged.

A bounded candidate for reducing the measured diagnostic overhead is to reuse
root/viewport transforms and per-control paths within one control-tree traversal.
The existing collector repeatedly recomputes transforms and ancestor clipping,
including once for every ItemList item. Any optimization must preserve exact
embedded-window, clipping, scroll, cap and input-routing behavior; it is **not
qualified or admitted by this record**. The existing actual-input coordinate test
and a comparison against the old collector are required before such a change
can support a performance claim.

No native material laws, native/Rapier fixed quanta, world ownership, persistence
identity or source/runtime compatibility policy were changed for these
measurements.

## Original artifact receipts

Each ZIP below was downloaded through the GitHub Actions artifact API and its
SHA256 and size matched the artifact metadata before its reports were inspected.
The inner report paths are part of the original ZIPs.

| Route | Artifact | ZIP SHA256 | Core report path |
|---|---|---|---|
| Chromium compatibility | [15436299067](https://github.com/techrote/cybersand/actions/runs/46540432743/artifacts/15436299067) | `ec9af2fdf06be4127d126d5c4f001cd940ee8dd7f6ea3c7310633a8f0751ae3e` | `chromium-compat/report.json` |
| Chromium threaded | [15436688968](https://github.com/techrote/cybersand/actions/runs/46540432743/artifacts/15436688968) | `bae10e380cc2c96b69320af75962a0a8e9f8ef3223f7b40b4668348c5873fc55` | `chromium-threaded/report.json` |
| Firefox compatibility | [15435764182](https://github.com/techrote/cybersand/actions/runs/46540432743/artifacts/15435764182) | `c3e654b8885df4b885cc64d7458a71cfbf5f5bd05ba2a238d644b68f91ebcd3c` | `firefox-compat/report.json` |
| Firefox threaded | [15436547801](https://github.com/techrote/cybersand/actions/runs/46540432743/artifacts/15436547801) | `35da29b2aca3f54d25a7673ea650067649f86e4bcc7b796dec2230470c3093a9` | `firefox-threaded/report.json` |

Original inner core report SHA256 values, in the same order:

- `ab5ac9589d9db4bd3c55199935d11096c29d2f7409e76240696e58ed8f4eb2dc`
- `409a8ddd2933c96485abf00afb74463728c8efeb0e7cae130ea62c0b0e1d9726`
- `83af9f2a312b76c257242c0200f045a609b1544e0f2eb3524f32a2f97b11f249`
- `e40e797ee5c2e6c45acd4f01c6782d131b2d65d7253a443e8be245181d3f8789`

Advanced-tools evidence reported by lane A:
[artifact 15436992822](https://github.com/techrote/cybersand/actions/runs/46540432743/artifacts/15436992822),
ZIP `0f06e6b5b46a42281562041801e3107b4aae05574135e1289682f4e6dabb7047`,
original report `edc011bc3f9ff93ad80c090c1faeddac44c1a005419788e474360ff40896dbdd`.
The first-source application and native identities inside the original build and
source manifests remain authoritative for those runtime bytes.


## Qualified observer optimization at the next application checkpoint

Application source
[`deb9c71c5fba2ea11f7296bbfb04b09192296dd4`](https://github.com/techrote/cybersand/commit/deb9c71c5fba2ea11f7296bbfb04b09192296dd4)
includes a bounded observer optimization. A collection pass reuses copied root,
viewport and control transforms; ItemList scroll offsets and item/tab paths are
computed once per control. The next pass constructs new geometry, so movement,
resize and scroll remain live. Scene property names are cached against a weak
scene reference and invalidated by actual property-list or script-change signals;
observed property values are still read fresh.

The [pinned hosted build gate](https://github.com/techrote/cybersand/actions/runs/46546298549/job/142297811551)
passed **217 checks**. Its fixture compares exact ordered output against the
unchanged original collector from blob
`c0263257f6e2f5011e22ef8b69ab54f14606a2fc`,
including compensated embedded windows, resize/movement, scrolling, hidden
windows, disabled/selected items and global/per-list caps. Actual engine ItemList
and TabBar input reaches the reported target. Separate controls prove dynamic
property invalidation, real script replacement and teardown. Existing actual-input
coordinate (18), focus (16), observation-clock (21), synchronous-owner (67) and
capture-identity (27) gates also passed at this source.

The fixture measured 48 alternating pairs after warmup on one unchanged
359-entry control tree in hosted Linux Godot 4.7. It also compared the actual
Main script's 419 property names. No native World tick or browser renderer was
measured:

| Timed operation | Original mean / p50 / p95 | Optimized mean / p50 / p95 |
|---|---:|---:|
| Collect 359 control entries | 1377.396 / 1379 / 1412 µs | 1250.542 / 1249 / 1270 µs |
| Obtain Main property names | 587.250 / 589 / 608 µs | 0.458 / 0 / 1 µs |

The collector mean is **9.21% lower** and median **9.43% lower** in this paired
fixture. Repeated reflection is removed after the initial schema read. The zero
cached median is timer quantization at microsecond resolution, not a claim of
zero work or an infinite speedup. Timing was recorded without a pass/fail speed
threshold; semantic equivalence and real input were the hard assertions.

This qualifies reduced cost in the tested traversal/reflection sections. It does
not establish a browser FPS improvement or owner-hardware latency result. New
previous-observation phase receipts separate inspection, test-only control
collection, serialization and JavaScript publication so the browser effect can
be assessed independently.

The first attempted gate at source
`87fb48497af0bf17b70a6a698027c4f50a57880f`
failed on a warning-as-error in the new fixture: an inferred `weakref`
value needed an explicit `WeakRef` annotation. The one-line fixture
correction changes no production observer code. That original failure remains at
[run 46545553709, job 142295218934](https://github.com/techrote/cybersand/actions/runs/46545553709/job/142295218934);
its compatibility evidence artifact is
[15438208104](https://github.com/techrote/cybersand/actions/runs/46545553709/artifacts/15438208104),
API-recorded SHA256
`e4116299c20dc1c2af807820fe2292474687333266f22bdb791bd0c49854be7c`.

The successful original receipt and all 48 timing samples are retained in
[artifact 15437574351](https://github.com/techrote/cybersand/actions/runs/46546298549/artifacts/15437574351),
`cybersand/cybersand/build/qualification/web-observer-collection.log`,
verified ZIP SHA256
`c8e2bc9a39663e30fc20b7c92815041131daa5e3ef37987ef6a18882da524984`.
The original 2,100-byte log has SHA256
`052037dc18a2f4203318371cdd797483ee3992791a65651b4933585f5d916063`.
Both the failed and successful ZIP bytes were independently downloaded and matched
the API digests. The retained original failed 611-byte fixture log has SHA256
`0e329a027095faefa2ea9139ed4e6899b85b7303d92160ea021476259bb0c16b`.
The numerical values above agree between the original artifact log and the decoded
job log.
