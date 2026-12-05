# PERF-ENGINE-001 interim findings (30 November 2026)

> **Status (closure, 30 Nov 2026):** Historical (001). Superseded where it conflicts by `PERF-ENGINE-001-FINAL.md`, the canonical synthesis.

Research / Draft / HOLD. Source: accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
Machine: owner Windows 11, Ryzen 5 5600X (6C/12T), TITAN RTX. Native builds are local
(llvm-mingw clang 23.1 `-O3 -DNDEBUG`; g++ 13.3 for profiling); none of them is CI custody.
Production source is unchanged; every instrumented build described here is a scratch copy.

## 1. Headline: the post-spawn Wave warm-up dominates in-game Mixed2048 throughput

**Symptom.** In game, a Mixed2048 native tick takes about **28–34 ms** (p50). The World is
lockstep-coupled to Rapier: each 60 Hz physics callback publishes a body sample and steps
only after the worker completes it (hold reason `native_sample`). So physics ran at about
31–35 steps/s and native ticks at about 13–15/s after each Place, Reset or Restore.

**Attribution.** Each step below changes one thing relative to the previous one:

| Evidence | Result |
|---|---|
| Headless `engine_bench game_mixed` (gameplay Water bundle, 6 workers), warmed 200 ticks | 4.7 ms per tick |
| Headless Godot `simulation_tick` through the production `prepare_liquid_world`, warmed | 5.0 ms (6 workers), 22 ms (1 worker) |
| In-game diagnostic DLL (scratch), per-tick scheduler log | Full region, 71 cores, 16–20 jobs per phase, **6 workers participating**, same visited cells as headless |
| In-game phase timers | `advance_wave_flow` **27 ms of a 28.8 ms tick**; the four cell-scan phases together about 1.3 ms |
| In-game pool counters | 10 dispatches per tick; wake delay of the first task 8 µs; summed task time 143 ms per tick against 25 ms in the fast probe; per-task thread cycles at the same ~3.7 GHz; 0–1 page faults inside `World::tick` |
| In-game Wave diagnostics | **256 solved chunks per tick** (the whole 2048² canvas) against 58 in the warmed headless World |
| Headless, measured from construction (5 bodies) | ticks 0–90: **28.9–29.1 ms**; ticks 90–180: 8.2–8.9 ms |

**Cause.** The pool, wake latency, contention, rendering and page faults are all ruled out.
Every spawn constructs a fresh World in which every Wave chunk is woken. A chunk keeps being
solved until it has accumulated `sleep_after` = 90 quiet ticks, including chunks with no
Water at all. At in-game rates that is about 6 s after every Place, Reset or Restore, longer
than the witness's 3 s post-admission window. The headless measurements were warmed, which
is why they looked 6× faster.

**Owner-visible consequence.** For roughly the first 90 ticks after every Mixed2048 spawn,
the simulation runs at about 15 ticks/s and physics at about 35 steps/s instead of near the
60 Hz caps.

**Not noise.** The 35 against 59 steps/s difference the owner noticed between runs fits this
mechanism: it depends on how much of each run's window falls inside the post-spawn warm-up.
Uncapping render (`max_fps` 0, vsync off) made it worse, because the render thread then
competes during the heavy Wave ticks.

## 2. Secondary findings

- **Transient body mask cost.** With the full Workbench mask and 5 spread bodies, the settled
  Wave tick goes from 4.7–5.3 to 8.2–8.4 ms: flux and apply roughly double on the mask path.
- **Epoch wrap.** The update epoch is 8 bits (cell bits 56–63). Every 256 ticks
  `begin_tick` clears every resident cell's epoch on the owner thread: +2.8 ms on that tick at
  2048² (5.3 M cells). The owner suggested a 10-bit epoch; that changes the physical hash
  stream and CYPS, so it would need an identity transition. An exact alternative is a
  parallel clear.
- **Small worlds run serially.** With `parallel_job_threshold` = 8, many 512² workloads
  have fewer than 8 jobs per phase and run on one thread, for example ordinary Water at
  512 with 188 ns per visited cell.
- **Physics diagnostics observer.** Enabled on the prepared path; no measurable cost.
- **Heaviest steady-state workload.** PressureFlow at 2048 late takes 70 ms per tick
  (about 14 ticks/s).
- **Allocations outside the tick.** About 2,050 page faults per tick interval in game, outside
  `World::tick` (Main and render publication), against 0 in the probe. Unattributed; that
  is the next host-side lead.

## 3. Ranked next candidates

1. **Exact Wave warm-up skip.** Do not run the full solve on chunks that provably cannot
   change: no Water, zero flux, weight and meta, and no solved neighbour supplying flux.
   Their quiet counter and woken flag still advance exactly as a solve would, because
   `wave.quiet` is part of the physical hash. A digest oracle is required. Expected
   saving: about 20 ms per tick for the first 90 ticks after every Mixed2048 spawn, which
   would bring in-game physics back toward 60 steps/s.
2. **Mask-path cost in Wave flux and apply** with bodies present: +3.5 ms per tick in the
   settled state.
3. **Parallel epoch-wrap clear:** −2.5 ms every 256 ticks at 2048².
4. **Main and render allocation churn:** the 2,050 page faults per interval.
5. **PressureFlow 2048 throughput.**

## Reproduction

- `tools/perf_engine/`: `engine_bench.cpp` (workloads and flags, including `--bodies`,
  `--gap-us`, `--task-barrier` and `--spikes`), `build_bench.sh`, `run_matrix.py`,
  `lockstep_cadence.py`, `symbolize_profile.py`, `gd_tick_probe.gd`.
- Scratch diagnostic patches: `patch_ticklog.py`, `patch_phases.py`, `patch_wavelog.py`,
  `patch_pool.py` and `patch_cycles.py`. They are retained outside the repository and are
  never production source.
