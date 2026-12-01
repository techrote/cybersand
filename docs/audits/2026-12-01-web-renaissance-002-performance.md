---
title: WEB-RENAISSANCE-002 source-bound browser performance and qualification
status: Current
document-kind: evidence
scope: Source-bound hosted costs through final application 38bb6136; all-profile performance and composed-envelope qualification; no owner-hardware acceptance
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../operations/documentation-maintenance.md, 2026-11-30-web-renaissance/runtime-delivery-dd352.json]
---

# WEB-RENAISSANCE-002 source-bound browser performance and qualification

This historical evidence record characterizes successive, explicitly identified runtimes. It does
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
At this first checkpoint, the apparatus had no source-matched results. The later
threaded results appear below; the default pool remains unchanged.

A bounded candidate for reducing the measured diagnostic overhead is to reuse
root/viewport transforms and per-control paths within one control-tree traversal.
The existing collector repeatedly recomputes transforms and ancestor clipping,
including once for every ItemList item. Any optimization must preserve exact
embedded-window, clipping, scroll, cap and input-routing behavior. At this first
source checkpoint it was not yet qualified. The later source-specific **217-check
qualification** and paired measurements are recorded below; they do not relabel
the earlier runtime.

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


## Dedicated reference and pacing qualification at deb9c71c

[Run 46546298549](https://github.com/techrote/cybersand/actions/runs/46546298549)
also ran each browser's compatibility and threaded packages sequentially on the
same hosted VM. Both **threaded routes passed** all ten private reference rows,
terminal-state comparisons, global-setting checks, three rendered pacing
conditions, normal navigation, warm source identity and their existing strict
console assertions. The aggregate performance jobs failed because **both
compatibility routes failed before producing a reference row**. The threaded
successes are not an all-profile performance pass.

The source is `deb9c71c5fba2ea11f7296bbfb04b09192296dd4`; both threaded reports
declare application-input SHA256
`86e046f5a35ccbddaf150528433b827ddba7ab885863ccf64ce6a6e2f93e639f`
and packaged native module SHA256
`f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.
These are the source/package identities retained in the served build manifest,
not a new claim that JavaScript rehashed executing native code. Runtime versions
were pinned Godot 4.7, Chromium 141.0.7390.37 on Linux and Firefox 142.0.1 on Windows.
Both report four logical processors and use hosted software rendering.

### Compatibility probe failure remains recorded

Compatibility reports retain `{sequence:0,status:"starting"}`, no partial rows,
and the unchanged 180,000 ms progress timeout in `collectReferencePerformance`.
Their original consoles contain startup messages but no explanatory script error;
neither browser reported a page exception. This is no measurement of native
throughput or a slow reference turn.

The new probe selected its requests through a typed-array assignment whose false
branch was an untyped `[1]` literal. A standalone control using that exact
conditional on available Godot 4.7.2 reproduced an Array-to-Array[int] runtime
error for false and successfully evaluated true. This control is a different
engine patch release, not the pinned Web qualification. Commit
[`edfa85480e983cbecb71a15ea39e0497eab62d07`](https://github.com/techrote/cybersand/commit/edfa85480e983cbecb71a15ea39e0497eab62d07)
replaces the conditional with typed branches and adds a six-check pinned-engine
fixture that calls both profile selections and verifies independent returned
storage. At that checkpoint the compatibility failures still required a
source-matched replay; the all-profile closure at `afe40da` is recorded below.
No wait, route budget or assertion was relaxed.

### Equal-work native reference

Each row constructs a fresh, private native reference World, rebuilds the same
Sand/Water fixture, runs ten warmup ticks and 120 measured ticks, and performs the
same deterministic replenishment. It neither mutates the player's World nor
changes the global worker preference. Native timing excludes copied per-tick
statistics and terminal export/hash; completed wall rate includes those readbacks,
one process-frame yield per tick, browser scheduling and launcher rendering.
Terminal export/hash is separately recorded: approximately 99–125 ms per Chromium
row and 483–509 ms per Firefox row.

The requested sequence is 1, 2, 4, 6 and Auto, with both sizes at each request.
Six is clamped to four on these hosts; Auto also resolves to four. Thus this is a
three-capacity experiment, with extra four-capacity observations, not a test of six
simultaneously executing native workers. It is one fixed-order sweep per browser,
not randomized repetitions or an owner-hardware comparison.

| Hosted threaded route | Requested → configured workers | 480 native mean / p50 / p95 | 480 completed ticks/s | 960 native mean / p50 / p95 | 960 completed ticks/s |
|---|---:|---:|---:|---:|---:|
| Chromium / Linux | 1 → 1 | 28.088 / 27.420 / 37.690 ms | 9.339 | 99.069 / 94.930 / 121.380 ms | 7.253 |
| Chromium / Linux | 2 → 2 | 26.962 / 25.290 / 39.555 ms | 8.733 | 77.975 / 76.750 / 95.655 ms | 6.858 |
| Chromium / Linux | 4 → 4 | 25.368 / 23.500 / 39.235 ms | 8.764 | 64.053 / 63.850 / 73.890 ms | 7.156 |
| Chromium / Linux | 6 → 4 | 27.130 / 25.640 / 40.515 ms | 8.739 | 66.112 / 65.200 / 80.470 ms | 7.118 |
| Chromium / Linux | Auto → 4 | 27.022 / 26.280 / 36.750 ms | 8.675 | 65.639 / 64.540 / 78.435 ms | 7.124 |
| Firefox / Windows | 1 → 1 | 112.720 / 112.220 / 126.880 ms | 7.700 | 443.409 / 441.440 / 472.060 ms | 2.144 |
| Firefox / Windows | 2 → 2 | 83.181 / 81.720 / 97.660 ms | 10.291 | 297.214 / 294.280 / 328.120 ms | 3.122 |
| Firefox / Windows | 4 → 4 | 66.812 / 65.960 / 81.060 ms | 12.284 | 223.982 / 223.500 / 243.780 ms | 4.092 |
| Firefox / Windows | 6 → 4 | 66.933 / 65.920 / 81.420 ms | 12.283 | 223.332 / 222.620 / 242.040 ms | 4.100 |
| Firefox / Windows | Auto → 4 | 67.012 / 67.520 / 81.140 ms | 12.261 | 223.056 / 222.360 / 243.600 ms | 4.102 |

All 120 measured ticks in every multiworker row report actual task participation
by more than one pool worker, with maximum distinct claimants matching configured
capacity two or four. Each such tick has four parallel phases. The native scheduler
reports 64 jobs per 480 tick and 225 per 960 tick. A claimant count is neither
simultaneous occupancy nor utilization; no per-thread busy-time distribution was
collected.

The [retained native pool](https://github.com/techrote/cybersand/blob/deb9c71c5fba2ea11f7296bbfb04b09192296dd4/native/src/persistent_worker_pool.hpp) owns
persistent threads and uses explicit dispatch completion before retiring borrowed
task context. Its all-worker barrier and wake-up/dispatch work remain potential
costs. This experiment measures their net contribution inside native time, not
individual barrier or idle intervals, and does not justify changing that lifetime
contract. In the [same source's phased tick](https://github.com/techrote/cybersand/blob/deb9c71c5fba2ea11f7296bbfb04b09192296dd4/native/src/world.cpp),
phase selection/write-domain preparation happens before each dispatch and job
effects are merged afterward by the owner. The four phase boundaries remain at
both sizes while scheduled jobs rise from 64 to 225. **Source-based inference:**
fixed dispatch/serial overhead can therefore consume a larger share of the
smaller fixture; that is consistent with its weaker observed scaling. Individual
preparation, barrier and merge durations were not isolated, so no percentage of
lost speedup is attributed to one of them.

**Measured consequence:** explicit four versus one reduces mean native time by
35.35% at Chromium 960 (1.55× native throughput) and 49.49% at Firefox 960
(1.98×). At 480, the reductions are 9.68% and 40.73%. Chromium's 960 completed wall
rate remains approximately 7.25 versus 7.16 ticks/s, while Firefox's rises from
2.14 to 4.09 ticks/s. The native improvement therefore does not imply an equal
browser-presentation improvement. The Chromium residual includes the deliberate
frame yield and non-native browser work; it is not labeled GPU time.

These results provide no evidence that a smaller default pool improves the tested
native reference. Four is the fastest measured native configuration at 480 and
960 apart from small variation among the three requests resolving to four.
The default remains unchanged. The eight running and twenty-four spare pthread
records in earlier observations remain separate from these actual native
task-claimant measurements.

Terminal level hashes match across every requested count **and both browser
engines** for each size:

- 480: `806a1656d139cbebdf89b6a5a6279d6fe135a6b18b358388512535f54eeff945`;
  6,897,197 accumulated moves in every measured row.
- 960: `34edc53243d4edb2e01699c568053dcf4608edfb67f05b3ae4ff969323435750`;
  29,801,477 accumulated moves in every measured row.

That is bounded terminal-level parity after equal completed work, not proof of a
complete dynamic replay or every possible material state. Global worker setting
stays zero/Auto before and after all rows.

### Rendered pacing separates callback cadence from game-time progression

The application comparison imports the same 475-byte authored start before each
condition through the ordinary browser file chooser. Both browsers retain the
identical original download, SHA256
`f456d08154e8a0886e7dfc6aae357ae8ff6d46d7e8b2f5da287a9765028098c0`.
It is a **blank 512×512 start with no authored edits, sources or actors**. This
measures the ordinary application and scheduling floor; it is not a dense-world,
painting, Rapier-actor or 1024/2048 performance acceptance.

The visible choices are Responsive (maximum two physics steps/callback), One step
(one) and Maximum ticks (eight). The nominal measurement window is eight wall
seconds; it ends on an available observation. Physics remains 60 Hz and every
native/Rapier quantum is unchanged. Different conditions complete different
semantic work over their wall windows.

| Hosted threaded route | Visible callback limit | Measured wall window | Native ticks/s | Process callbacks/s | Native-step seconds / wall second at 60 Hz |
|---|---:|---:|---:|---:|---:|
| Chromium / Linux | 2 | 9.440 s | 3.813 | 1.907 | 0.064 |
| Chromium / Linux | 1 | 8.714 s | 1.951 | 1.951 | 0.033 |
| Chromium / Linux | 8 | 9.932 s | 15.304 | 1.913 | 0.255 |
| Firefox / Windows | 2 | 8.077 s | 27.980 | 13.990 | 0.466 |
| Firefox / Windows | 1 | 8.462 s | 15.008 | 15.008 | 0.250 |
| Firefox / Windows | 8 | 8.085 s | 59.742 | 11.627 | 0.996 |

On this blank Firefox scene, Maximum ticks approaches 60 native ticks/s while
process callbacks fall from 13.99 to 11.63/s. One step gives 15.01 callbacks/s but
only 15.01 native ticks/s. In Chromium, process cadence remains about 1.9/s across
the three choices, while native progression scales with the admitted steps per
callback. These are visible scheduling tradeoffs, not a new faster simulation or
an unchanged realtime claim. Native-step seconds use ticks/60 only to expose
wall-clock progression; they do not imply equal state at equal wall time.
Process callback rate is not measured GPU presentation or display scanout.

Observed play/pause acknowledgment upper bounds range from approximately
5.0–6.6 seconds in Chromium and 1.1–1.7 seconds in Firefox. They include ordinary
control delivery, helper scheduling and observation, and are not physical
input-to-pixel latency. They remain useful qualification observations rather than
a reason to claim the UI reacts at those exact delays.

### Current observer and owner costs

The new phase receipts show where an observed sample spends its elapsed time.
The following means use subsampled previous-completed observations in the
Responsive condition; every sample contains the same 67 control entries and the
scene-property cache build count stays at two:

| Hosted threaded route, Responsive limit 2 | Inspection | Test control collection | Serialization | Bridge publication | Sampled observations |
|---|---:|---:|---:|---:|---:|
| Chromium / Linux | 10.435 ms | 2.876 ms | 3.231 ms | 0.900 ms | 7 |
| Firefox / Windows | 35.401 ms | 13.985 ms | 12.433 ms | 1.082 ms | 16 |

For the matched first/last retained sample window in Chromium Responsive
(8.931 seconds, shorter than the route's 9.440-second endpoint window), complete
owner sections total 303.950 ms across 34 turns: 3.40% of that wall window.
Main process totals 15.499 ms across 17 callbacks. Completed observer sections
total 309.526 ms across 16 observations: 3.47%.

For Firefox Responsive, the retained endpoints match the 8.077-second route
window. Owner sections total 3,441.726 ms across 226 turns (42.61%);
Main process totals 197.022 ms across 113 callbacks; observer sections total
924.577 ms across 15 observations (11.45%). These are elapsed-section fractions,
not CPU utilization, and the observer still includes test-only control collection.
Rapier-step samples are zero in this no-actor workload; they do not establish
Rapier's cost under gameplay. Last material upload values describe the most recent
world installation and must not be assigned to every running frame.

The test collector has a measured 9.21% paired reduction in its separately
qualified native fixture. These browser samples quantify its remaining cost but
do not supply a before/after browser A/B comparison: scene workload, observation
payload and hosted conditions differ from the first-source core runs. No browser
FPS speedup is claimed. Inspection and serialization remain visible future
profiling targets; no additional production change is admitted from these
subsampled values alone.

The 480/960 private fixtures and blank 512 pacing route do not replace large-world
qualification. In particular, the predecessor's dense-2048 approximately
1.595-second native turn and approximately 860 MB allocated WASM capacity remain
explicit limitations. Capacity is not live allocation or a leak. These reference
runs do not establish owner-GPU startup, large-world responsiveness, worker
occupancy or physical paint latency.

### Dedicated-run receipts

Both complete ZIPs were downloaded and independently SHA256-verified against
GitHub artifact metadata before report analysis. The failed compatibility reports
and successful threaded reports share each original artifact.

| Browser job | Original artifact | ZIP bytes | ZIP SHA256 |
|---|---|---:|---|
| Chromium [142299548580](https://github.com/techrote/cybersand/actions/runs/46546298549/job/142299548580) | [15440460551](https://github.com/techrote/cybersand/actions/runs/46546298549/artifacts/15440460551) | 8,621,352 | `f3922db1c7869d8b1759baac210b76e6e1c0b90b4fdfd19f3ed1b9eb804a2df6` |
| Firefox [142299548498](https://github.com/techrote/cybersand/actions/runs/46546298549/job/142299548498) | [15438883967](https://github.com/techrote/cybersand/actions/runs/46546298549/artifacts/15438883967) | 13,900,378 | `83c7bc4920c89bb0125c2aa511ee26370f12fb07daa31275e41fa42f5a699e19` |

Original inner report SHA256:

| Path within the corresponding artifact | SHA256 |
|---|---|
| `performance-chromium-compat/report.json` | `d16f322da5b8da960bbeee0d2752e8d652c8b2a67c0a56eaa15c49e7497a3851` |
| `performance-chromium-threaded/report.json` | `7126eaa7d7994f9a269470047fffb1239dec02e4f7a4d135f55a9ed4fa30cd61` |
| `performance-firefox-compat/report.json` | `b7a375e9c1a937b97de18619f5a7258e9a4509b36d8ea75f5157a8c341e48a45` |
| `performance-firefox-threaded/report.json` | `c8e4b1b7229b3b5ffdd223f7ebf821a4206c59484d8d5008be2cd9b7ec70702e` |

Within the successful `performance-*-threaded/` directories, the unmodified
`reference-performance.json` files retain all 120 per-tick timing and
participation samples per row. Their SHA256 values are
`1d9e126e25aa099f96752e71af374b26519c1842150ac2e4252b39e54391d2a1`
(Chromium, 99,255 bytes) and
`84d0e44d6a7674fe0527854052e0393e1cd8789ac97ea871e726a887fc2f72c3`
(Firefox, 98,829 bytes).
The original `application-performance.json` files retain every subsampled
application observation: SHA256
`ba83ecb957b81e33bae7ebc68e22190fb8058d19d5b0a49dc830e7e7e0f643d6`
(Chromium, 1,690,197 bytes) and
`05eba3c0fca53ffccc9a825fc8be8c982e738a5dba2774cce75645daa329d563`
(Firefox, 4,093,984 bytes).


## All-profile performance qualification at afe40da

[Run 46554831244](https://github.com/techrote/cybersand/actions/runs/46554831244)
builds source
[`afe40daea3a6029da633f1416aff1db3d905b0e6`](https://github.com/techrote/cybersand/commit/afe40daea3a6029da633f1416aff1db3d905b0e6),
tree `f4c478855af94fa916bfad77f124c4196a9d7cff`.
Dedicated performance jobs
[Chromium/Linux 142329390949](https://github.com/techrote/cybersand/actions/runs/46554831244/job/142329390949)
and
[Firefox/Windows 142329390845](https://github.com/techrote/cybersand/actions/runs/46554831244/job/142329390845)
both passed. Each runs compatibility and threaded packages sequentially on the
same hosted VM. All four routes completed native references, unchanged global
worker-setting checks, three rendered pacing conditions, navigation, reload
identity and strict console gates: **27/27 checks per compatibility route,
35/35 per threaded route**.

This closes the compatibility probe defect in both actual browsers. It preserves
the failed `deb9c71c` reports and does not turn a fixed-order sweep into owner
acceptance. No worker default or pacing policy changed. Both hosts advertise four
logical processors. Godot remains pinned 4.7; Chromium 141.0.7390.37 uses hosted
Linux/SwiftShader and Firefox 142.0.1 uses hosted Windows/Microsoft Basic Render
Driver. These are not measurements of the owner's TITAN RTX.

Manifest identities agree across browsers for each profile. They declare packaged
bytes, without claiming a second hash of executing WASM memory.

| Profile | Application-input SHA256 | Packaged native SHA256 |
|---|---|---|
| Compatibility | `02d715fbf06f954aa9ed1d4c21414dc5aa39580b5185c4098af22ce56f56ec7e` | `586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34` |
| Threaded | `0918c69dc7d07a0b06b4ef40ae3b1be25d32d8c9e40aef058e19732067b08c0f` | `c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada` |

### Pinned controls and repeated observer measurement

The compatibility build's native-qualification artifact
[15443890544](https://github.com/techrote/cybersand/actions/runs/46554831244/artifacts/15443890544)
was downloaded and independently SHA256-verified: 14,954 bytes,
`67c1e7b9124a47d9356bbb39dde7c6eb43a97fd9da4be699481bfa3cb460e589`.
It retains passed profile-selection 6/6, collector 217/217, focus 21/21,
coordinate 18/18, observation-clock 21/21, synchronous-owner 67/67,
capture-identity 27/27 and Engine Lab clock 61/61 controls.
The focus fixture distinguishes an embedded Godot popup retaining held input
from genuine DOM focus loss retiring that input.

All 48 alternating original/optimized collector pairs retained exact equivalence
and live geometry/scroll assertions. Original/new means were
2,490.979/2,192.229 microseconds: **11.99% lower mean collection cost**.
Medians were 2,501/2,187 microseconds, 12.55% lower. Separate property-name lookup
means were 867.563/0.750 microseconds; the cached result approaches clock
quantization, making a large speedup multiple misleading.
This is repeated evidence for the bounded observer optimization in a pinned
native fixture, not a percentage improvement in browser FPS or input latency.

Original logs are under `cybersand/cybersand/build/qualification/` in the ZIP:

| Log | SHA256 |
|---|---|
| `web-observer-collection.log` | `4af7a54558a29130989047a63f5fe57229f479e89fbe2911e8dfa01ef78cff77` |
| `web-focus-input.log` | `cf58c48174241164e6d3c5d5cfa893988f937be3c9556f038650e9f4c8c288f0` |
| `web-performance-profile.log` | `779a4e3576ea9e424c79ecec19a6724d84296fdba96678d89b2bd55a9bd54db8` |
| `web-observation-clock.log` | `a2a6b960204cd45cbe5ed9584e93c10338d389894a35a7d5579bd4246f2f32d5` |

### Equal-work native results

The private fixture contract is unchanged: fresh native Worlds, identical
Sand/Water construction and replenishment, ten warmup and 120 measured turns per
row, export hashing outside the timed native step. Fixed request order does not
control thermal/order effects or repeated-trial variance. Native-call means and
completed wall throughput after browser yields remain separate quantities.

| Browser/profile | Requested / actual native capacity | 480 mean native ms | 480 wall turns/s | 960 mean native ms | 960 wall turns/s |
|---|---|---:|---:|---:|---:|
| Chromium compatibility | 1 / 1 | 20.254 | 10.086 | 57.409 | 10.448 |
| Chromium threaded | 1 / 1 | 18.275 | 11.987 | 56.693 | 10.490 |
| Chromium threaded | 2 / 2 | 19.739 | 10.502 | 48.299 | 9.592 |
| Chromium threaded | 4 / 4 | 18.854 | 11.137 | 42.888 | 9.797 |
| Chromium threaded | 6 / 4 | 17.796 | 11.235 | 43.378 | 9.816 |
| Chromium threaded | Auto / 4 | 18.645 | 11.246 | 43.271 | 9.858 |
| Firefox compatibility | 1 / 1 | 114.572 | 7.735 | 442.189 | 2.159 |
| Firefox threaded | 1 / 1 | 114.955 | 7.588 | 449.253 | 2.115 |
| Firefox threaded | 2 / 2 | 84.339 | 10.219 | 301.471 | 3.085 |
| Firefox threaded | 4 / 4 | 67.272 | 12.228 | 224.754 | 4.074 |
| Firefox threaded | 6 / 4 | 67.928 | 12.176 | 224.744 | 4.074 |
| Firefox threaded | Auto / 4 | 67.363 | 12.246 | 224.824 | 4.078 |

All 24 rows produce the same terminal-state hash for their side across both
browsers and profiles: 480
`806a1656d139cbebdf89b6a5a6279d6fe135a6b18b358388512535f54eeff945`;
960 `34edc53243d4edb2e01699c568053dcf4608edfb67f05b3ae4ff969323435750`.
That equality is specific to these fixtures, not every cross-platform workload.

The 960 native mean falls 24.35% from one to four workers in Chromium and 49.97%
in Firefox. Actual task claimants reach two and four in the corresponding rows.
Six and Auto both select four on these hosts: no six-worker pool or owner
twelve-logical-processor configuration is qualified. Claimants establish task
participation, not continuous occupancy or useful CPU utilization. Prewarmed
Emscripten pthread counts remain separate.

Chromium's shorter native work still does not improve wall throughput: 960
one-worker completes 10.490 turns/s versus 9.797 with explicit four. Relative to
compatibility, threaded Auto has a 24.63% shorter native mean but a 5.65% lower
wall rate. Browser yields, presentation and scheduling remain material.
The small 480 fixture cannot justify a different default: its three four-worker
request forms bracket the one-worker mean in this single fixed-order sweep.
Firefox's 960 threaded Auto has a 49.16% shorter native mean than compatibility
and about 1.89 times its wall throughput. Both profiles remain useful physical
comparison candidates; threaded mode is not universally faster.

Absolute Chromium costs differ substantially from `deb9c71c` without a native
optimization between those sources. The cross-run difference is not attributed
to a production speedup.

### Rendered pacing and matched elapsed costs

Each visible pacing condition imports the same 475-byte blank 512 authored start
through ordinary UI: SHA256
`f456d08154e8a0886e7dfc6aae357ae8ff6d46d7e8b2f5da287a9765028098c0`.
It has no edits, active sources or actors. The route exercises two, one and eight
physics steps per callback, keeps the semantic rate at 60 Hz and restores the
original mode. Every table entry is **native turns/s / process callbacks/s**,
not GPU-completed FPS or input-to-pixel latency.

| Browser/profile | 2 steps/callback | 1 step/callback | Up to 8 steps/callback |
|---|---:|---:|---:|
| Chromium compatibility | 7.259 / 3.629 | 3.661 / 3.661 | 28.969 / 3.621 |
| Chromium threaded | 7.093 / 3.547 | 3.568 / 3.568 | 28.034 / 3.504 |
| Firefox compatibility | 28.927 / 14.581 | 15.443 / 15.443 | 60.216 / 12.709 |
| Firefox threaded | 28.331 / 14.165 | 15.140 / 15.140 | 60.121 / 12.000 |

Finite-window endpoint alignment allows approximately 60.2 turns/s; native and
Rapier quanta never change. One-step pacing offers somewhat more callback
opportunities in Firefox while reducing wall-clock simulation progression.
Chromium's callback rate remains near 3.5–3.7/s despite substantially different
admitted native work. These visible modes trade game-time progress against
browser-service opportunities, without proving owner-GPU smoothness.

Cumulative phase differences use the same first/last retained Responsive samples:

| Browser/profile | Matched wall ms | Complete owner ms (% wall) | Main process ms | Observer ms (% wall) |
|---|---:|---:|---:|---:|
| Chromium compatibility | 8,271.940 | 214.195 (2.59%) | 21.165 | 149.145 (1.80%) |
| Chromium threaded | 8,176.626 | 205.296 (2.51%) | 20.143 | 186.105 (2.28%) |
| Firefox compatibility | 8,504.120 | 3,466.200 (40.76%) | 200.260 | 950.700 (11.18%) |
| Firefox threaded | 8,118.380 | 3,360.876 (41.40%) | 198.014 | 906.360 (11.16%) |

Owner cost includes commands, admitted native work and publication. Main process
excludes physics callbacks and browser rendering. Observer cost includes 67 test
control entries, inspection, serialization and bridge publication. These elapsed
sections are not CPU utilization; the remainder is not uniquely a GPU cost.
The last upload sample may still describe World installation rather than each
blank running frame. Chromium compatibility's harness interval is 8,816.645 ms,
whereas this retained pair spans 8,271.940 ms; their denominators must not mix.

### Original dedicated-performance receipts

Both ZIPs were independently downloaded and SHA256-verified before analysis.
They retain both profile reports, full native samples, original application
observations, screenshots and authored starts.

| Browser artifact | ZIP bytes | ZIP SHA256 |
|---|---:|---|
| Chromium [15444696241](https://github.com/techrote/cybersand/actions/runs/46554831244/artifacts/15444696241) | 17,226,732 | `0555449e8e8eb85b3acd04c3195ab2c24f7acfee157f76e1a55ceb9b58d29d93` |
| Firefox [15443358116](https://github.com/techrote/cybersand/actions/runs/46554831244/artifacts/15443358116) | 24,026,314 | `49d80912d62d82e789b8bdc2f5fd124845aae58cfc8cd1f4054c2c4caf761d19` |

Original inner-file SHA256 values:

| Artifact path | Report | Reference performance | Application performance |
|---|---|---|---|
| `performance-chromium-compat/` | `e522592e20a8534943e424eb5bfcc5ff7aebc4967b905a9482d70ea948f1f0ff` | `401b0ff90c65287790e241ea17c005c8359decf834d734f799cfe2c9363e0645` | `f9ec2fc1e66f19fcf72b2f1e921f6b098f0c7afed13b6ac8cf98767ca65973f7` |
| `performance-chromium-threaded/` | `107034e949d35e56fa6c827fffa0cd368ee76f19a178d51b0b223dbcc7188b89` | `800d6a2936b5e4ec5d1e6019854327001ac2172b7b5b0b015a2ab581aa85d5d9` | `e5891f053823e759885e1c3fef4ae7cfe9f89de18c0f4f932da8951ffa42a2ef` |
| `performance-firefox-compat/` | `0380871e096308a897643127f6867c3d8f8fe17e345ef413aee269de8d2338f0` | `18ae53c6a157823d1069a533a817e96f4a76f2a35e53c797c130e93cdda8faaf` | `fc391c3591f6944f78ca57dda4add5e76fc40d5666f3d549276a07505e348cd1` |
| `performance-firefox-threaded/` | `95b4e5ec2cf173aabdb250b28d242dd618c7d1a74ece45d46a3b3595d35d0c7c` | `400875da1af2c551c17f5287b88afd4b22dc4740d0309f003a725ab930975b6c` | `572aa4a941784a9754dffa8e922599d5512eb513843b6b2817d4a8d4ce1a6339` |

Column filenames are `report.json`, `reference-performance.json` and
`application-performance.json`. Reference lengths are 19,480/98,453 bytes
for Chromium compatibility/threaded and 19,557/99,059 for Firefox. Application
lengths are 2,586,724/2,672,502 and 4,042,914/4,097,583 bytes respectively.
Lossless gzip copies of original JSON are retained with both raw and compressed
checksums; those containers are not replacement source receipts.

## Large-world evidence and retained Chromium route failure

The same `afe40da` packages ran the composed ordinary 1024/2048 envelope route.
Firefox compatibility passed 19/19, including both accepted generator paths,
real pointer painting, native progression, navigation, reload and console gates.
Chromium threaded passed 14 positive checks, including 1024 progression and 2048
installation/painting, then exhausted the unchanged 1,200-second whole-route
budget in a screenshot. **Its 2048 native progression and final navigation/reload
were not reached.** Dedicated performance passes do not turn that integrated
failure into a pass.

### Firefox dense-world cost separation

1024 uses accepted GEN-007 Deepworks and 2048 uses native strata-natural. Their
authored-start hashes are respectively
`c89786947fe507488b1bab17578c98ebda03bed0cf5db41a1574ab0be1428978`
and `07b5649a698c93cf9a9dd34fe469510cc538a87030e21ceb8465460d95637d5f`.
The larger World does not stretch the accepted bounded Deepworks grammar.

Each pair below uses `envelope-SIDE-actual-native-brush` and
`envelope-SIDE-native-progression`. **Both endpoints are paused**; their interval
includes ordinary Play/Pause and observation acknowledgement, not an isolated
steady active window. Tick deltas include admitted stopping turns as well as the
route's minimum progression assertion.

| Firefox compatibility | App wall ms | Native ticks / callbacks | Complete owner ms (% wall) | Main process ms | Observer ms | Allocated WASM capacity bytes |
|---|---:|---:|---:|---:|---:|---:|
| 1024 | 11,649.920 | 54 / 68 | 6,982.480 (59.94%) | 280.800 | 1,473.060 | 300,154,880 |
| 2048 | 98,178.900 | 52 / 63 | 92,837.480 (94.56%) | 328.000 | 1,824.620 | 861,995,008 |

Last completed native turns took 78.420 and 1,655.000 ms: individual retained
durations, not steady-rate averages. The cumulative owner maximum reaches
20,524.760 ms during 2048 installation, a separate admission stall.
The complete 2048 UI sequence takes 381.421 seconds, including generation,
installation, material selection, painting and progression.

Dense 2048 here is dominated by synchronous native-owner work; the blank
Chromium controls spend only about 2.5% of their matched wall windows in that
owner. Treating both as a generic rendering or simulation problem would target
different costs incorrectly. Full-route RAF medians and final instantaneous
`ticks_per_second` must not be reported as active dense-world throughput.
WASM linear capacity is not native live allocation, process RSS or leak evidence.
This correctness pass does not establish responsive owner-hardware dense 2048.

### Chromium route-budget cause

The original failure occurs at elapsed 1,201,031.567 ms. A screenshot starts with
only 8,637.986 ms of route budget left and times out. The report has zero engine
console errors and no native startup failure. The last complete native painting
observation is at 1,191,241.938 ms; 2048 simulation has not started.
This proves budget exhaustion, not a native deadlock or a screenshot-specific
graphics defect.

| Original Chromium phase | Duration |
|---|---:|
| 1024 generator form to verified preview | 236.396 s |
| 1024 installed to before native brush | 139.362 s |
| 2048 generator form to verified preview | 416.855 s |
| 2048 installed to before native brush | 148.407 s |

Both previews fit their existing 600-second operation cap. Each long
installed-to-brush interval selects Heat Shield Tile, last of 131 material
options. The helper opens the real popup and delivers **131 serial ArrowDown
presses** followed by Enter. Only 0.708 and 0.896 seconds of cumulative native
owner work occur in those respective intervals; the approximately 288 seconds
must not be reported as simulation time.

Pinned Godot
[`5b4e0cb0f` PopupMenu](https://github.com/godotengine/godot/blob/5b4e0cb0f/scene/gui/popup_menu.cpp)
wraps ArrowUp from no focused item to the last selectable item. The matching
[OptionButton mouse-open path](https://github.com/godotengine/godot/blob/5b4e0cb0f/scene/gui/option_button.cpp)
scrolls the selected item without assigning keyboard focus.
An actual standalone mouse-open control on available Godot 4.7.2 starts focused
at -1 and selects index 130 with either 131 ArrowDown presses or one ArrowUp.
This patch-release control is separate from pinned browser qualification.

The accepted A9 harness correction chooses the nearer popup edge through ordinary
key events, records direction/count/elapsed time, and retains exact selected-index
acknowledgement, every downstream native/paint assertion and the route budget.
It changes harness traversal cost, not native throughput. A source-bound
integrated replay remains required; the original failure stays retained.

### Original large-world receipts

Both ZIPs were independently downloaded and SHA256-verified before analysis.

| Profile/artifact | ZIP bytes | ZIP SHA256 | Original report SHA256 |
|---|---:|---|---|
| Firefox compatibility [15443124666](https://github.com/techrote/cybersand/actions/runs/46554831244/artifacts/15443124666) | 8,171,236 | `090924b513d8b8ff40d0d477300a002534ebc39495988580a67d26f9c56b34d6` | `47aae3f2fc9b53112fa82fa2b2fb5e4e9b9c74f1e44300e79aa5ef6666a791f9` |
| Chromium threaded [15444662724](https://github.com/techrote/cybersand/actions/runs/46554831244/artifacts/15444662724) | 5,787,491 | `178d919b7cf770aa040e51f01714e9a365225f2fb97c00212e64f66a459e7661` | `86d97b49596e437ed11673d8f1440a3c54434bdfa239adef66c5e1d5f853171e` |

## Final application 38bb6136: performance and composed-envelope closure

[Run 46569061728](https://github.com/techrote/cybersand/actions/runs/46569061728)
qualifies application source
[`38bb6136fba15f0a1d6bd796cbce94f6b8c4c208`](https://github.com/techrote/cybersand/commit/38bb6136fba15f0a1d6bd796cbce94f6b8c4c208),
tree `c71e0961b92046783b4ed3a7b932abdd225673f1`.
Both dedicated performance jobs pass both profiles: 27/27 compatibility and
35/35 threaded checks in each browser. Both complete 1024/2048 envelope routes
pass 19/19, including native generation, installation, exact material selection,
pointer painting, progression, normal navigation, warm identity and console gates.
The earlier failures above remain original historical evidence.

These are new hosted executions with explicit identities. Windows Firefox uses
Microsoft Basic Render Driver; Linux Chromium uses SwiftShader. They do not
qualify the owner's Windows 11 / TITAN RTX experience. No worker default, semantic
native/Rapier quantum, whole-route budget or assertion was relaxed. Browser
versions remain Firefox 142.0.1 and Chromium 141.0.7390.37 with pinned Godot 4.7.

### Final runtime identities and bounded native reference

| Profile | Application-input SHA256 | Packaged native SHA256 |
|---|---|---|
| compat | `5893d28041e6394427223b6388e5720740a84ebd3d05a6187a9e8bfc42997c02` | `586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34` |
| threaded | `cb78ffaf9e836a97c42a0f3d3a646e7f1d7e5f6fd8a658f2fc5b3aacb48dbe22` | `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4` |

The complete declared native-input inventories and Godot C++ library hashes
match `afe40da`. Compatibility native bytes also match; threaded native bytes
differ, so byte-identical threaded reproduction is not established. Both module
identities remain recorded separately. Neither the shared source inventory nor
the reference fixtures authorize silently treating different runtime hashes as
compatible checkpoints.

All 24 reference rows retain the same per-side terminal hash as the preceding
runs: 480 `806a1656d139cbebdf89b6a5a6279d6fe135a6b18b358388512535f54eeff945`,
960 `34edc53243d4edb2e01699c568053dcf4608edfb67f05b3ae4ff969323435750`.
Here 480 and 960 are native World side lengths: 480×480 and 960×960 cells,
not tick counts. Each fresh private Sand/Water World completes ten warmup and
120 measured native turns. Global settings remain unchanged. Full distributions
and every per-turn sample are retained in the original reference files.

| Browser/profile | Requested / actual workers | 480×480 mean ms/turn | 960×960 mean ms/turn | 960×960 completed wall turns/s |
|---|---|---:|---:|---:|
| Chromium compat | 1 / 1 | 17.917 | 60.030 | 9.666 |
| Chromium threaded | 1 / 1 | 17.131 | 57.414 | 10.554 |
| Chromium threaded | 2 / 2 | 19.100 | 50.255 | 9.608 |
| Chromium threaded | 4 / 4 | 19.009 | 43.029 | 9.883 |
| Chromium threaded | 6 / 4 | 18.417 | 43.068 | 9.839 |
| Chromium threaded | Auto / 4 | 17.665 | 43.901 | 9.846 |
| Firefox compat | 1 / 1 | 100.901 | 377.010 | 2.535 |
| Firefox threaded | 1 / 1 | 105.464 | 394.619 | 2.424 |
| Firefox threaded | 2 / 2 | 73.904 | 254.485 | 3.648 |
| Firefox threaded | 4 / 4 | 59.516 | 192.022 | 4.809 |
| Firefox threaded | 6 / 4 | 59.144 | 191.479 | 4.774 |
| Firefox threaded | Auto / 4 | 58.956 | 192.969 | 4.773 |

The Chromium 960 native call becomes shorter with four workers, while its
completed wall rate falls from 10.554 to 9.883 turns/s. Firefox's corresponding
wall rate rises from 2.424 to 4.809. Requests for six and Auto again resolve to
four on these hosts. Recorded task claimants show actual participation, not
continuous occupancy or simultaneous useful work; spare prewarmed pthreads are
not native simulation workers. A smaller or larger owner pool is not justified
by this single fixed-order sweep. The global policy stays unchanged.

### Presentation cadence, game-time progress and observer scope

The ordinary UI imports the same 475-byte blank 512 authored start for each
visible pacing condition (SHA256
`f456d08154e8a0886e7dfc6aae357ae8ff6d46d7e8b2f5da287a9765028098c0`).
There are no active sources or actors. Every entry below is native turns/s /
process callbacks/s, not GPU-completed FPS or physical input latency.

| Browser/profile | 2 steps/callback | 1 step/callback | Up to 8 steps/callback |
|---|---:|---:|---:|
| Chromium compat | 7.333 / 3.667 | 3.681 / 3.681 | 29.255 / 3.657 |
| Chromium threaded | 7.157 / 3.579 | 3.599 / 3.599 | 27.661 / 3.534 |
| Firefox compat | 26.992 / 13.496 | 14.412 / 14.412 | 59.875 / 11.515 |
| Firefox threaded | 26.273 / 13.137 | 14.021 / 14.021 | 59.899 / 11.084 |

The visible trade remains explicit: one-step pacing slows wall-clock simulation
progress while allowing somewhat more callbacks in Firefox; Chromium's callback
floor changes little. Eight-step mode lets the blank Firefox scene approach its
unchanged semantic 60 Hz. These are not large-world or owner-GPU promises.

Matched Responsive observation windows put synchronous-owner elapsed cost at
2.54%/2.35% of Chromium compatibility/threaded wall time and 44.42%/39.16% in
Firefox. Corresponding observer costs are 2.29%/1.84% and 10.41%/10.63%, including
67 test-mode control entries. As before, these elapsed sections do not uniquely
attribute the remaining time to GPU work or CPU utilization.

The final pinned native observer fixture passes 217/217. Its 48 alternating pairs
measure original/new mean collection cost of 2,322.771/2,148.354 microseconds,
**7.51% lower in this fixture**. That is a bounded instrumentation reduction,
separate from menu navigation, native throughput and physical interaction latency.
Its original log SHA256 is
`b9ec2e637c2e53fe4682b7276daf64a7e9b85a11c6cd33d414132509d6c0c09d`.
The original build-evidence ZIP is artifact
[15450365039](https://github.com/techrote/cybersand/actions/runs/46569061728/artifacts/15450365039),
15,633 bytes, SHA256
`a55676fdaff010392425b178b81f57fa6cc41567566921aa44ade5fe9c41559f`.
The same pinned gate retains passed focus 21/21, observation-clock 21/21 and
profile-selection 6/6 controls; the actual OptionButton traversal fixture passes
20/20 under the project's real canvas transform.

### A9 closes the complete Chromium envelope within its existing budget

Chromium's original `afe40da` route failed at 1,201.032 seconds before 2048
progression. The final complete composition passes in **482.446 seconds**, within
the unchanged 1,200-second route budget. Firefox passes in **246.951 seconds**.
Both use the same accepted 1024/2048 authored-world hashes recorded above.
Every material journal retains target index 130 of 131 (Heat Shield Tile, native
material 131), using one real ArrowUp followed by Enter and exact-index
acknowledgement. No live application setter bypasses the popup.

Two timing scopes remain separate: matched installed-to-before-brush observations
cover opening/selecting/acknowledging the material, while the new key journal
starts after the popup has opened and its next frame is observed.

| Browser / side | afe installed-to-before-brush s | Final same interval s | Final key + acknowledgement s |
|---|---:|---:|---:|
| Chromium / 1024 | 139.362 | 4.753 | 1.657 |
| Chromium / 2048 | 148.407 | 5.427 | 2.282 |
| Firefox / 1024 | 12.242 | 1.445 | 0.548 |
| Firefox / 2048 | 12.234 | 1.652 | 0.563 |

The reduction from 131 redundant ArrowDown presses to one ArrowUp is an actual
harness scheduling improvement. The complete route still exercises both Worlds
and all original downstream checks. It is not a simulation optimization. Preview
and individual native-turn costs also differ between the independently hosted
runs, so the entire end-to-end duration reduction is not attributed to A9.

### Final large-world costs remain explicit

These are the same paused painted-to-paused progression endpoint pairs used
above. They include ordinary Play/Pause and observation acknowledgement rather
than isolating steady active throughput. Chromium and Firefox are different
hosts and profiles, so the table is not a controlled 2048 threading comparison.

| Browser/profile / side | App wall ms | Native ticks / callbacks | Owner ms (% wall) | Last native turn ms | Allocated WASM capacity bytes |
|---|---:|---:|---:|---:|---:|
| Chromium threaded / 1024 | 15,106.080 | 42 / 52 | 1,439.155 (9.53%) | 19.340 | 360,185,856 |
| Chromium threaded / 2048 | 21,116.315 | 44 / 54 | 10,507.972 (49.76%) | 197.405 | 889,323,520 |
| Firefox compat / 1024 | 6,579.600 | 52 / 72 | 3,931.080 (59.75%) | 48.060 | 300,154,880 |
| Firefox compat / 2048 | 45,426.520 | 52 / 74 | 42,287.980 (93.09%) | 741.100 | 864,157,696 |

The final Firefox dense-2048 interval remains 93.09% native-owner elapsed work;
its last retained native turn takes 741.100 ms and the owner maximum reaches
10,602.100 ms during installation. Chromium's 2048 owner maximum reaches
3,985.136 ms. These are real admission/turn stalls despite passing correctness.
Main process/observer cumulative costs for the final 2048 windows are respectively
175.420/762.800 ms in Firefox and 113.392/391.840 ms in Chromium. Allocated WASM
capacity remains a capacity measure, not live native allocation, process RSS or
a leak diagnosis. Sparse/resting-2048 practicality and physical owner latency
are not established by these dense specimens.

### Final-source original artifact and report receipts

Every archive below was downloaded and SHA256-verified against GitHub metadata
before analysis. Original JSON bytes and screenshots remain in those archives;
local analysis retained unmodified reports and lossless JSON compression.

| Artifact | ZIP bytes | ZIP SHA256 |
|---|---:|---|
| Chromium performance [15450151580](https://github.com/techrote/cybersand/actions/runs/46569061728/artifacts/15450151580) | 16,826,183 | `a45a5361579cc02afff0c8da35f4b9ba5439f937d846c65b9a0cdbd71baba245` |
| Firefox performance [15449797517](https://github.com/techrote/cybersand/actions/runs/46569061728/artifacts/15449797517) | 24,086,685 | `f9987b21ec3a03d21109cc89161ba3ca905002b41bb4cd13ca28fc30f6de4cbe` |
| Chromium envelopes [15449752117](https://github.com/techrote/cybersand/actions/runs/46569061728/artifacts/15449752117) | 7,183,192 | `d94f9783336474069e28d0316f2f8243f55f2844692d46dfcbad5ccb18666f64` |
| Firefox envelopes [15450340938](https://github.com/techrote/cybersand/actions/runs/46569061728/artifacts/15450340938) | 6,941,015 | `45b078c1eab805b0b57e60ec0b7992005f5a8314af51db82a1f183a55c9f6cb7` |

| Original file | SHA256 |
|---|---|
| `performance-chromium-compat/report.json` | `168b7a1d5edd252c715d297891ea4b724ff2c0a33219b84e44a7c18a3c6bb005` |
| `performance-chromium-compat/reference-performance.json` | `7783c306237f51f9630b17293f3031bd18db190182206189ef6b95fd1847de27` |
| `performance-chromium-compat/application-performance.json` | `b2f473961953749dd780a502712ebba6823a0a7139d5a6ae630f5bb7cf090846` |
| `performance-chromium-threaded/report.json` | `cad24a7809580d750fba5b23f46e6a36ac0afe7e35bbaef7c510a21cdf0f5e9c` |
| `performance-chromium-threaded/reference-performance.json` | `06cdd0139fe8ca9214ffec00cd93d05ac7bdf3b34c05bbfbfe60b78af8bc8bf3` |
| `performance-chromium-threaded/application-performance.json` | `0d6a32c5dfec28d458d88b463c120f454c6e576bf6d6fd8e0868b587dcf4c1ab` |
| `performance-firefox-compat/report.json` | `132b6e293e327c407967a074562a22afadf3aa6f3c39aeb5d2dfce87d6046a87` |
| `performance-firefox-compat/reference-performance.json` | `5e66c41ca69456d90bebca21944e1f5995686fdb78106b4fd0c9cadfd5747b61` |
| `performance-firefox-compat/application-performance.json` | `06f36db31d4c0ebf4c665d14f05a5e475ac564a29c597759b312d73603454837` |
| `performance-firefox-threaded/report.json` | `435a1f5586397098a3ce9d0bd30c99494e9648f6c31ea479ee2de82b70a44414` |
| `performance-firefox-threaded/reference-performance.json` | `c8aadb1d2c62e4e3631841247625151f2210168c0d9afb4232d345a0a6aa20b0` |
| `performance-firefox-threaded/application-performance.json` | `24f32f38d0b7b85c1c090dafb404cebab794b1d4da1750e23f3c5e5949200fcd` |
| `extended-chromium-threaded-envelopes/report.json` | `2b018a53d2167ee94d45537c024ece42ff761a1c9c670eba470df65871444dad` |
| `extended-firefox-compat-envelopes/report.json` | `1279d5831fe17502de5ee6a06a6038a4f8763b0775d28f6872b30e0565c7109e` |

The final source passes these qualification routes; disposition remains
**Draft/HOLD pending physical Windows/Firefox owner evaluation**. Earlier source
failures, incompatible-runtime refusals and the limits of hosted rendering remain
part of the delivery record.
