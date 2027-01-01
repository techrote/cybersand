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
@@COST@@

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

@@REPLAY@@

Two earlier versions were worse, and only measuring showed it:

- The first decided after four pairs and began at half the capacity. On Windows it
  cost up to a fifth on large pools: `rooms` at eight workers took 5.55 ms with
  every worker and 6.51 ms with the trial. A trial now runs until its pairs agree.
- The second kept trying one worker where two were allowed, and was 10 to 20%
  slower there. Two workers are now always kept.

Mean Wave time per tick at each fixed team, ms:

@@FIXED@@

## What does it change on real ticks?

@@FINAL@@

## What does a worker cost the rest of the game?

@@PACED@@

## Which Auto policy follows?

@@POLICY@@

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

@@CHECKS@@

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
