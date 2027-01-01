---
title: WaveFlow Renaissance II, worker pool and Auto policy
status: Current
document-kind: audit
scope: Experiments on the native worker pool and the automatic worker count, December 2026 to January 2027; one Ryzen 5 5600X, draft branch only, no owner acceptance implied
last-reviewed: 2027-01-01
related-documents: [2026-12-31-waveflow-renaissance-2.md, ../architecture/simulation-tick-and-threading.md, ../reference/configuration-reference.md, ../operations/web-threading.md]
---

# WaveFlow Renaissance II, worker pool and Auto policy

Branch `claude/wave2-pool`, from admitted main
`e05f658fb41845a35e2cb6573b4443c8fce071ca`. Results are identical for every worker
count and both pool modes; everything here is about time.

## How were the numbers made?

One machine: Ryzen 5 5600X, 6 cores, 12 threads. Native Windows numbers use the
shipped llvm-mingw toolchain. Linux numbers come from Ubuntu 24.04 under WSL 2 with
GCC 13.3. Timing ran under an exclusive lock that the other agents of this work
also honoured, but not every program on the machine did. The same code measured
twice differed by up to 10%, sometimes more, so differences below that are called
equal here.

WSL overstates what a barrier costs. Waking a thread there takes two to four times
as long as on Windows. An early comparison built with MSVC was discarded: MSVC runs
the new Wave row code about four times slower than the shipped toolchain.

- `native/bench/worker_pool_cost.cpp`: one dispatch of tasks of known length.
- `native/bench/wave_renaissance.cpp`: uncapped World ticks.
- `native/bench/worker_paced.cpp`: a World at 60 Hz beside two threads that each do
  4 ms of fixed work per frame, standing in for the main and render threads.

## What did the old pool spend?

Every dispatch woke every worker and waited until each had answered. Admitted main,
six workers on WSL, the four cell phases of a tick in `slosh`: 3.2 tasks with 12 µs
of work took 75 µs, and 128 µs with twelve workers. The dispatch alone, in µs
(median), on a pool whose threads had gone to sleep:

| Tasks | Workers | Windows old | Windows new | WSL old | WSL new |
|---|---:|---:|---:|---:|---:|
| 3 of 3 µs | 2 | 29.5 | 16.0 | 56.2 | 21.6 |
| 3 of 3 µs | 6 | 36.7 | 15.5 | 82.8 | 21.5 |
| 3 of 3 µs | 12 | 52.5 | 15.3 | 128.4 | 22.0 |
| 3 of 3 µs | 24 | 84.7 | 15.6 | 220.5 | 23.6 |
| 24 of 3 µs | 2 | 61.2 | 48.0 | 87.8 | 59.3 |
| 24 of 3 µs | 6 | 43.4 | 37.8 | 91.5 | 57.0 |
| 24 of 3 µs | 12 | 51.5 | 40.6 | 144.3 | 58.6 |
| 24 of 3 µs | 24 | 79.6 | 41.8 | 233.9 | 58.6 |
| 3 of 40 µs | 2 | 102.8 | 87.3 | 127.0 | 92.6 |
| 3 of 40 µs | 6 | 68.5 | 57.2 | 102.3 | 75.4 |
| 3 of 40 µs | 12 | 67.7 | 58.5 | 139.7 | 75.2 |
| 3 of 40 µs | 24 | 76.8 | 59.4 | 234.8 | 74.6 |
| 24 of 40 µs | 2 | 506.3 | 507.9 | 537.9 | 539.9 |
| 24 of 40 µs | 6 | 197.6 | 200.9 | 248.9 | 244.2 |
| 24 of 40 µs | 12 | 150.0 | 170.6 | 201.4 | 216.2 |
| 24 of 40 µs | 24 | 154.7 | 173.1 | 205.9 | 217.3 |

## What is kept?

1. **Call only as many workers as the work is worth.** The caller works too and
   counts as one of the N.
2. **Close the dispatch when no task is left.** A thread that wakes late is not
   waited for and cannot touch the old work.
3. **Stay awake briefly between passes.** Workers that were just used watch for
   50 µs. No setting from 0 to 120 µs was clearly better on real ticks, and the
   processor time of a 60 Hz game did not change measurably.
4. **Stand aside for long work.** See the placement finding below.
5. **Find the team by trial** where tasks wait for one another, as the Wave solve
   now does.

## Where do six workers run on Windows?

Not on six cores. A pool of six used 4.1 physical cores on average, eight used 5.1
and twelve 5.9, counted from the processor each task ran on. This is why more
workers than cores help on Windows, and it is the main argument for raising Auto.
Setting affinity would fix it directly and was ruled out by the owner.

A caller that keeps working during a long pass made placement slightly worse: the
flux pass of `curtain` took 18% longer at four workers and 6% at six. Letting the
caller sleep and a pool thread take its place removed that.

## How good is the trial?

Nine scenes were recorded at every fixed team from 1 to 12, twice, on both
systems, and the trial replayed against the recordings. Constants were chosen on
six scenes; `mixed`, `deep` and `flood` were recorded afterwards and came out
alike. Wave time with the trial, relative to the best fixed team in hindsight and
to always using every worker. The average is 1.020 and 0.959, the worst case 1.12
(`rooms` and `flood` on Windows with twelve workers, which keep gaining up to
twelve).

The [trial replay](waveflow-renaissance-2/replay.txt) lists the two ratios and final team for each recording.

Two earlier versions were worse, and only measuring showed it:

- The first decided after four pairs and began at half the capacity. On Windows it
  cost up to a fifth on large pools: `rooms` at eight workers took 5.55 ms with
  every worker and 6.51 ms with the trial. A trial now runs until its pairs agree.
- The second kept trying one worker where two were allowed, and was 10 to 20%
  slower there. Two workers are now always kept.

Mean Wave time per tick at each fixed team, ms:

See the [fixed team recordings](waveflow-renaissance-2/fixed.txt) for capacities 1 through 12.

## What does it change on real ticks?

Median of four tick means in ms, main / new solver with old pool / new solver with adaptive pool. The [Windows](waveflow-renaissance-2/final_win.csv) and [WSL](waveflow-renaissance-2/final_wsl.csv) sweeps finished by 07:05 UTC. One state hash per scene on each platform. These are donor builds. The pool alone can cost time at small counts.

| Platform | Scene | 2 | 6 | 12 | 24 |
|---|---|---|---|---|---|
| win | rooms | 45.74 / 13.10 / 13.33 | 21.34 / 5.61 / 5.65 | 14.88 / 3.97 / 4.06 | 14.58 / 4.12 / 4.19 |
| win | mixed | 42.90 / 9.95 / 9.66 | 21.79 / 5.12 / 5.09 | 17.70 / 4.57 / 4.27 | 17.97 / 4.64 / 4.18 |
| win | deep | 13.50 / 2.96 / 3.21 | 6.53 / 1.39 / 1.48 | 4.93 / 1.27 / 1.21 | 5.00 / 1.33 / 1.32 |
| win | flood | 7.26 / 1.80 / 1.67 | 3.58 / 1.10 / 1.07 | 3.07 / 1.14 / 1.05 | 3.19 / 1.23 / 1.03 |
| win | slosh | 2.84 / 0.50 / 0.53 | 1.68 / 0.29 / 0.28 | 1.46 / 0.28 / 0.28 | 1.56 / 0.28 / 0.29 |
| win | glug | 7.73 / 2.64 / 2.57 | 4.63 / 1.77 / 1.73 | 3.79 / 1.87 / 1.62 | 3.76 / 1.97 / 1.70 |
| win | curtain | 9.43 / 1.98 / 2.02 | 5.15 / 1.53 / 1.51 | 4.69 / 1.62 / 1.46 | 4.76 / 1.69 / 1.45 |
| win | light | 2.08 / 0.39 / 0.39 | 1.40 / 0.28 / 0.27 | 1.42 / 0.30 / 0.27 | 1.52 / 0.31 / 0.27 |
| win | bodies | 14.09 / 3.70 / 3.65 | 6.48 / 2.05 / 1.83 | 4.98 / 1.75 / 1.46 | 4.96 / 2.17 / 1.50 |
| win | canvas@water-silly | 3.52 / 1.30 / 1.25 | 2.24 / 1.14 / 1.08 | 2.08 / 1.24 / 1.12 | 2.18 / 1.32 / 1.09 |
| win | canvas@water-silly-adv2 | 4.79 / 1.79 / 1.68 | 2.97 / 1.21 / 1.14 | 2.48 / 1.23 / 1.11 | 2.63 / 1.34 / 1.09 |
| wsl | rooms | 40.38 / 12.60 / 12.88 | 18.37 / 5.72 / 5.40 | 15.75 / 5.19 / 4.45 | 17.14 / 6.04 / 4.69 |
| wsl | mixed | 39.96 / 10.67 / 10.30 | 19.87 / 5.65 / 5.38 | 19.13 / 5.65 / 5.46 | 19.73 / 6.86 / 4.78 |
| wsl | deep | 12.38 / 3.52 / 3.54 | 6.29 / 1.70 / 1.64 | 5.82 / 1.73 / 1.43 | 6.32 / 2.05 / 1.41 |
| wsl | flood | 6.76 / 1.93 / 1.78 | 3.82 / 1.27 / 1.04 | 3.82 / 1.52 / 1.05 | 4.36 / 1.98 / 1.07 |
| wsl | slosh | 2.78 / 0.55 / 0.51 | 1.75 / 0.34 / 0.30 | 2.08 / 0.39 / 0.33 | 2.75 / 0.59 / 0.30 |
| wsl | glug | 6.95 / 2.73 / 2.46 | 4.45 / 1.79 / 1.64 | 4.35 / 2.48 / 1.57 | 4.91 / 3.27 / 1.61 |
| wsl | curtain | 8.34 / 2.11 / 2.08 | 4.89 / 1.51 / 1.34 | 4.82 / 2.01 / 1.31 | 5.31 / 2.37 / 1.35 |
| wsl | light | 2.02 / 0.43 / 0.41 | 1.49 / 0.31 / 0.30 | 1.78 / 0.51 / 0.30 | 2.29 / 0.70 / 0.29 |
| wsl | bodies | 12.06 / 3.75 / 3.83 | 5.96 / 2.16 / 1.90 | 5.55 / 2.33 / 1.80 | 6.07 / 3.46 / 1.74 |
| wsl | canvas@water-silly | 3.34 / 1.41 / 1.28 | 2.44 / 1.19 / 0.94 | 2.56 / 1.53 / 0.95 | 3.24 / 1.90 / 0.96 |
| wsl | canvas@water-silly-adv2 | 4.59 / 1.90 / 1.73 | 2.80 / 1.39 / 1.13 | 2.95 / 2.09 / 1.07 | 3.42 / 2.48 / 1.09 |

## What does a worker cost the rest of the game?

The [pipeline](waveflow-renaissance-2/pipeline.txt) includes the old and new pool at 4 ms. The follow-up [failed invocation](waveflow-renaissance-2/decide.txt) produced no samples. Passing all arguments directly to the Windows executable produced the [matched measurements](waveflow-renaissance-2/decisive.txt) below. Each row takes the median of three forward/reverse pairs of 150 ticks after 60 warmup ticks. Frame work uses two arithmetic threads. CPU is a process cycle estimate, in ms per tick. Late counts are totals across the three pairs.

| Scene | Frame ms | Workers | Tick mean | Tick p95 | Frame p95 | Frame p99 | CPU | Late |
|---|---|---|---|---|---|---|---|---|
| rooms | 4 | 5 | 6.19 | 7.54 | 4.35 | 5.06 | 38.41 | 3 |
| rooms | 4 | 6 | 5.60 | 6.73 | 4.53 | 5.96 | 40.46 | 6 |
| rooms | 4 | 7 | 5.32 | 6.16 | 5.83 | 6.55 | 42.98 | 0 |
| rooms | 4 | 8 | 4.89 | 5.80 | 5.38 | 8.61 | 44.30 | 7 |
| rooms | 4 | 10 | 5.00 | 6.38 | 8.21 | 9.44 | 51.47 | 0 |
| rooms | 8 | 5 | 6.46 | 7.69 | 8.67 | 9.39 | 48.02 | 4 |
| rooms | 8 | 6 | 5.95 | 6.75 | 9.08 | 9.93 | 50.46 | 7 |
| rooms | 8 | 7 | 5.49 | 6.35 | 9.68 | 11.86 | 51.57 | 1 |
| rooms | 8 | 8 | 5.06 | 5.83 | 10.30 | 12.77 | 52.81 | 0 |
| rooms | 8 | 10 | 4.92 | 5.85 | 13.99 | 17.84 | 56.13 | 5 |
| mixed | 4 | 5 | 5.40 | 6.85 | 4.37 | 4.70 | 33.97 | 3 |
| mixed | 4 | 6 | 5.09 | 7.08 | 6.00 | 6.79 | 36.35 | 0 |
| mixed | 4 | 7 | 5.37 | 7.43 | 6.67 | 7.69 | 41.91 | 4 |
| mixed | 4 | 8 | 5.31 | 7.25 | 7.29 | 9.27 | 45.13 | 6 |
| mixed | 4 | 10 | 5.24 | 6.69 | 8.61 | 9.26 | 49.01 | 0 |
| mixed | 8 | 5 | 5.36 | 6.63 | 8.39 | 8.98 | 41.67 | 4 |
| mixed | 8 | 6 | 5.09 | 6.88 | 9.14 | 12.87 | 43.88 | 13 |
| mixed | 8 | 7 | 4.99 | 6.70 | 9.97 | 11.78 | 46.91 | 0 |
| mixed | 8 | 8 | 5.26 | 7.50 | 11.94 | 16.95 | 50.42 | 14 |
| mixed | 8 | 10 | 4.68 | 6.32 | 12.56 | 13.92 | 53.26 | 0 |
| glug | 4 | 5 | 2.18 | 2.61 | 4.26 | 4.44 | 19.38 | 3 |
| glug | 4 | 6 | 2.10 | 2.59 | 4.33 | 4.54 | 19.71 | 3 |
| glug | 4 | 7 | 1.95 | 2.41 | 4.39 | 4.59 | 20.19 | 0 |
| glug | 4 | 8 | 1.95 | 2.54 | 4.40 | 4.60 | 19.98 | 0 |
| glug | 4 | 10 | 2.25 | 3.12 | 5.27 | 6.89 | 20.74 | 5 |
| glug | 8 | 5 | 2.10 | 2.48 | 8.42 | 9.26 | 26.90 | 9 |
| glug | 8 | 6 | 1.84 | 2.20 | 8.34 | 8.63 | 27.16 | 8 |
| glug | 8 | 7 | 2.09 | 2.78 | 8.59 | 10.93 | 28.13 | 4 |
| glug | 8 | 8 | 2.02 | 2.49 | 8.54 | 8.84 | 28.67 | 0 |
| glug | 8 | 10 | 1.97 | 2.38 | 8.39 | 9.55 | 28.20 | 2 |

## Which Auto policy follows?

Six workers on the measured six-core, twelve-thread desktop. With 8 ms frame
work, eight instead of six cut the rooms tick from 5.95 to 5.06 ms but raised
frame p95 from 9.08 to 10.30 ms. In mixed it raised frame p95 from 9.14 to
11.94 ms and process CPU from 43.88 to 50.42 ms without reducing mean tick
time. Seven often split the difference. Five gave up rooms performance.
Ten could take the rooms frame p99 beyond 16.67 ms. The default favours frame
headroom. Explicit desktop requests still go through 32, subject to the host
and route. Larger Auto teams remain extrapolations up to 24.

The invocation was `cand_paced.exe SCENE workers=5,6,7,8,10 ticks=150 warm=60 repeat=2 frame_ms=N`
with literal scene and N passed to the executable. The original inner shell
could not rely on the outer loop variables. Windows executable SHA-256
`377c44cb92ed3d9d0431fda9cb7fee8201ae2ce0d0b5726bf70bde6a9f46d4f6`.
Run order was rooms, mixed, glug, each with 4 then 8 ms, repeated three
times. Interactive source work continued, with no concurrent local builds.

## What was tried and rejected?

- **Waking every worker with one call, then ignoring latecomers.** Simpler, but it
  still charges small Worlds for a large capacity.
- **Each woken worker waking one more.** 15 to 40 µs slower than waking up to four;
  from three up there was no difference.
- **Starting the longest tasks first**, from times remembered per task. It gained 7
  to 9% in `rooms` on WSL, lost 12% in `curtain` and changed nothing clear on
  Windows. The chained Wave solve then removed the case it was for.
- **Estimating the worth of a worker from task time in the Wave solve.** Its tasks
  wait for each other, so waiting would have counted as work.
- **A trial of a fixed four pairs**, as described above.
- **`alignas(64)` storage.** Over-aligned allocation imports `CXXABI_1.3.11`, above
  the Linux runtime floor. The pool pads instead.

## What was checked?

The retained [TSan excerpt](waveflow-renaissance-2/tsan.txt) records the pool, task completion and Wave Flow passes. It ends at the start of spill, so it supplies no spill verdict. The two full sweeps each contain 528 distinct round, scene, arm and worker combinations. The 90 follow-up rows agree on one final hash per scene.

## What is not known?

- Nothing above twelve hardware threads was measured. Auto for larger hosts is
  extrapolated. DevRig and XeonRig were not available.
- No Godot session was timed. The paced bench imitates the game's other threads; it
  is not the game.
- Hosts with two sockets or with fast and slow cores are untested. The trial should
  refuse workers that do not help there, but that is an expectation.
- Threaded Web was not run. Its Auto is capped at six, as before.
- Only the Wave solve uses the trial. Long dispatches of the cell phases and of
  Pressure Flow still call every worker their work seems worth.
