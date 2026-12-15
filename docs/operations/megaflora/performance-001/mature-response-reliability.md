---
title: Mature-world damage-response case reliability
status: Current
document-kind: guide
scope: Why the graphical test_megaflora_performance_app case intermittently exceeds its 1,200-second Windows watchdog, what was measured, and the remaining hosted experiment
canonical-for: [megaflora-mature-response-reliability]
last-reviewed: 2026-12-15
related-documents: [README.md, damage-response.md]
---

# Mature-world damage-response case reliability

**Draft/HOLD — MEGAFLORA-MATURE-RESPONSE-001.** Base: main
`0a172ca675c7b7ece438703c8ff7f10b568d8d6d`. This investigation changes no
product, runtime, CI, watchdog, fixture horizon or assertion. It adds bounded
instrumentation to the unchanged case, a log analyzer and a headless pacing
probe. The [evidence record](../../../audits/megaflora-mature-response-001/README.md)
holds the hosted index, local runs, commands and hashes.

## What the case does

`godot/tests/test_megaflora_performance_app.gd` (inheriting
`test_megaflora002_app.gd`, `test_megaflora_app.gd`,
`material_renaissance_002_test.gd`, `material_renaissance_test.gd` and
`test_art_undo.gd`) mounts the ordinary feature launcher and shared Workbench
with one native worker, installs the registered 2,048 × 1,024
[rest-cut recipe](../../../../godot/tests/fixtures/megaflora_performance_rest_cut.json),
and then:

| Step | Work |
|---|---|
| Growth | Ordinary Play until at least 32,768 ticks. The biology reaches native rest at about tick 8,300 ([damage-response analysis](damage-response.md)); the rest of the window is real-time idle Play. |
| Mature rest | 257 literal Steps, each requiring zero visits, jobs, eligible cores and moves. |
| Cut | Native readback of a 1,536 × 3 band, ordinary PAINT erasure of the living cells, exact erased-material readback and screenshot. |
| Response | Literal Steps (at most 4,096) until 32 consecutive zero-work Steps; about 640–720 Steps in practice. |
| Post-cut rest | Recapture, census and 257 more literal resting Steps. |
| Live edit and reopen | Running Sand brush, census, screenshot, Save Setup, Load and census. |

Five full-landscape censuses use 512 × 512 native captures. On Windows the
runner launches Godot 4.7 with `--rendering-method gl_compatibility
--rendering-driver opengl3_angle`; hosted Windows has no GPU, so ANGLE uses the
Microsoft Basic Render Driver (D3D11 WARP). Linux uses Xvfb and Mesa llvmpipe.
The outer case watchdog is 1,200 seconds. The growth window's own 1,800-second
internal limit is the pre-existing parent/child inconsistency recorded in the
[CI performance planning notes](../../ci-performance-infrastructure-001/regression-planning.md).

## Why it times out on Windows but not Linux (established cause)

**It is a cumulative overrun on hosted Windows software rendering, not blocked
progress.** Every timed-out attempt was still executing at its deadline, in
damage response or post-cut rest. Each Windows attempt runs the same phases at a
uniformly lower rate.

| Platform | Attempts | Wall seconds | Pre-growth start | Growth ticks/s | Rendered FPS in growth |
|---|---|---|---|---|---|
| Linux, llvmpipe | 8/8 passed | 730–841 | 13–16 s | 57–60 | 5.6–7.6 |
| Windows, WARP | 3 passed, 6 timed out | 990–1,082 (passes) | 55–113 s | 37.5–49.4 | 3.95–5.33 |

Three Windows-specific contributors are measured from the application's own
published counters:

1. **Worker cadence below 60 Hz.** The Workbench worker publishes once per
   turn at a 60 Hz target. Hosted Linux holds exactly 60.0 publications per
   second in every phase, including resting growth at 5.9 FPS. Hosted Windows
   holds only 42–54 per second, even while paused with zero native work. With
   32,768 fixed growth ticks, growth takes 656–860 seconds instead of the 546-second
   60 Hz floor: 110–310 seconds of the overrun.
2. **Startup.** The first growth sample arrives 55–113 seconds after launch on
   Windows against 13–16 seconds on Linux, before any tick-bearing phase.
3. **Frame cost on literal Steps.** Each literal Step costs exactly one rendered
   frame on both platforms. Locally, 0.99 ticks per frame in paused phases
   confirm the case does not wait redundant frames. Roughly 1,160 Steps therefore
   take 210–300 seconds at 4–5.5 WARP FPS. Locally, that frame is mostly
   viewport rasterization; Main's own `_process` takes about 1 ms.

Processor model alone does not decide the outcome. Attempt 2 of run
`49350977611` timed out on AMD Family 25 Model 17, the same class as both
~990-second passes. It was slower in every phase: startup 94 s, 4.1 FPS, 40 ticks/s.

**Not yet established:** why the Windows worker loses turns. Its pacing drops
any debt beyond `MAX_BACKLOG_TICKS` (3 intervals, 50 ms) in
`godot/scripts/simulation_worker.gd`, so any stall longer than 50 ms loses ticks
permanently. A worker starved behind CPU-bound software-rasterizer threads on
Windows Server would fit the data. So would a long lock hold on the Main thread
under contention. The local Windows 11 probe (below) does **not** reproduce the
shortfall, so neither mechanism is confirmed. No product change is proposed
before hosted Windows Server evidence exists.

## Clock and log reconciliation

* The runner's deadline fires at 1,200.0 s, but the process keeps running while
  two 12-second Windows diagnostic captures time out, then is retired. Rows
  stamped after the deadline (for example attempt 2's `mature-after-cut` at
  1,210.7 s) are post-deadline output. At the deadline attempt 2 was at
  damage-response tick 33,663, 1,197.4 s.
* Job console logs repeat output tails; identical rows are removed before
  analysis. Progress rows are sparse 10-second samples and the case log is the
  ordered source.
* The application's monotonic clock starts after the runner's. On hosted
  Linux and Windows its last sample precedes the runner's wall time.
* In local WSL2, Godot's `Time.get_ticks_usec()` ran 4.97% fast against system
  time (20.99 s against 20.00 s), so local application seconds and local "60 Hz"
  pacing are inflated. Local runs are compared only by runner wall time and only
  with each other.

## Local reproduction

Separate WSL2 Ubuntu 24.04 checkout at the base, the source-built Linux runtime
from run `49333846791` (equal to the committed LFS objects), pinned Godot 4.7,
Xvfb with Mesa 25.2.8 llvmpipe (LLVM 20.1.2, the hosted versions),
`taskset -c 0-3`, launched by the unchanged runner's own `run_case`. This is
graphical Linux evidence on a faster processor. It is not Windows WARP evidence.

Three alternating base/candidate pairs and two observer runs all passed with zero failures:

| Arm | Runs | Wall seconds (median, range) |
|---|---|---|
| Untouched base | B1, B2, B3 | 622.6 (611.3–625.2) |
| Instrumented candidate | C1, C2, C3 | 626.5 (614.8–626.8) |
| Base + observers | D1, D2 | 626.7, 611.3 |

The paired differences (+1.6, +3.9, +3.5 s) lie inside the 13.9 s baseline spread.
Pair 2 overlapped an unrelated local Pixelboats functional run (about 22:10–22:14 UTC) and
is flagged as contended; pairs 1 and 3 alone give +1.6 and +3.5 s. No
instrumentation cost is claimed or excluded at this sample size. Growth always took
32,768–32,771 ticks in about 547 application-clock seconds.

The observers show where time goes on llvmpipe:

* Resting growth worker turns are 16.68 ms apart with zero dropped-debt overruns
  and no material re-extraction.
* Resting literal Steps advance 0.99 ticks per rendered frame.
* `main.gd`'s own `_process` takes a median 1 ms. The root viewport's measured
  render CPU is 39–42 ms of each 55–63 ms frame, so literal-Step cost is software
  rasterization.

The headless pacing probe held 59.8–60.0 Hz on Windows 11 Pro and on Linux with
0, 4 or 8 CPU hogs on four cores, at normal or high priority and backlog 3 or 12.
Details and digests are in the evidence record.

## Changes in this branch

* **Instrumentation (test only).** `test_megaflora_performance_app.gd` adds a
  bounded monotonic phase budget (`MEGAFLORA_PERFORMANCE_PHASE`), plus
  `monotonic_usec`, `worker_overruns` and `worker_step_ms` on progress rows. The
  budget covers startup, fixture install, censuses, screenshots, cut, response,
  rest, live edit and reopen. It reads already published counters and adds no
  tick, frame, capture, pause or wait. Every assertion and horizon is unchanged.
* **Analyzer.** `tools/megaflora_performance/mature_response.py` reports the
  frontier at the deadline, post-deadline rows, duplicate tails, sampled or exact
  phases, worker cadence and remaining budget at damage readback, with focused
  tests in `test_mature_response.py`.
* **Diagnostics.** `pacing_probe.gd`/`pacing_probe.py` reproduce only the
  worker's pacing arithmetic under CPU contention. `mature_frame_observer.gd`
  inherits the complete case and samples per-frame values and three worker-trace
  windows. Neither is a qualification route.

## Player impact

No player-visible defect is established. Linux keeps real time in every
phase, and Windows 11 client scheduling kept the pacing loop at 60 Hz under
contention. The literal-Step frame cost is software rasterization, which a GPU
removes; Main's own process work is about 1 ms per frame. The deficit has been observed only on GPU-less Windows Server
runners, where WARP rasterization competes with the simulation for four
virtual CPUs. A physical Windows GPU control was not run: it would need the
shared desktop. Speeding up this harness would not by itself improve play.

## Original experiment proposal (14 December)

Run the instrumented case and the pacing probe on hosted Windows. On the
instrumented case, `worker_overruns` per phase separates dropped debt
(starvation or lock stalls beyond 50 ms) from a uniformly slower turn.
`python tools/megaflora_performance/pacing_probe.py --godot <Godot> --output <file>`
on the same runner tests Server 2022 scheduling directly. Only if dropped debt
dominates should a product change (backlog policy or worker priority) be
designed. It would be a separately reviewed, owner-visible pacing choice.
Hosted capacity and that run need owner coordination. The 1,200-second gate,
tick counts, graphics and assertions stay as they are.


## 15 December 2026 — bounded Workbench pacing candidate

On the integrated refinement baseline, the unchanged 1,200 s case on Windows
timed out again (49412382861 attempt 2, job 152138681505, 1200.066 s).
Instrumentation from #1026 on d72cb5afdbc6accf2bbae1773871482433ea95f0
(49439533411) measured **4,396 growth overruns** in 876.66 s before
damage. The same Windows Server runner's separate 20 s pacing probe held
60 Hz idle and 6.94 Hz with four CPU hogs. This is evidence of dropped
schedule debt. It does not identify the source of each stall or imply that
Windows clients with GPUs suffer the same loss.

[Paired run 49448248222](https://github.com/techrote/cybersand/actions/runs/49448248222)
used independent clean checkouts on each Windows 2022 host and Godot 4.7
ANGLE/WARP, one complete registered test per leg with original limits.
A is d72cb5af above. B is 89549e29b4547a616c3bbc2b9cf93742e637a85e.
Invoke the diagnostic workflow at 040ed7e0d3 with workflow_dispatch,
then apply tools/megaflora_performance/mature_response.py to each
test_megaflora_performance_app.log. Attempts 49446973157 and 49447577735
refused modified LFS paths before testing. Both runtimes are independently
materialized on each leg in the measured campaign.

| Run order | Leg | Growth seconds | Publications/s | Render FPS | Growth overruns | Full case seconds |
|---|---|---:|---:|---:|---:|---:|
| AB | A | 672.611 | 48.80 | 5.34 | 1944 | 992.441 |
| AB | B | 588.130 | 55.81 | 5.25 | 3816 | 930.145 |
| BA | B | 586.995 | 55.91 | 5.27 | 3894 | 917.466 |
| BA | A | 675.288 | 48.60 | 5.35 | 2001 | 1009.923 |

All four passed. Growth completed sooner in both orders despite *more*
threshold crossings. The counter increments when over budget, even if the
worker now keeps part of the debt. No graphics speedup or improved native
tick cost is claimed. An earlier unpaired B passed in 49443067795.

The integrated candidate extracts the calculation and additionally limits it
to the standard 16,667 µs tick interval. After a successful running Workbench
tick with no rigid states or body serial, a delay exceeding three intervals
but no greater than 200 ms retains three intervals. Longer stalls, nonstandard
rates, pause, reset and failure keep the old overrun reset. No changes to
physics steps, World authority, lockstep sample permission or test deadlines.
The automatic worker policy test exercises the bounds. The [threading
contract](../../../architecture/simulation-tick-and-threading.md) owns the
rule. Full integrated gates remain separate from diagnostic measurements.
