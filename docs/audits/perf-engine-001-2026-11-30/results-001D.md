# PERF-ENGINE-001D: cumulative optimisation results and large-world characterisation (30 November 2026)

> **Status (closure, 30 Nov 2026):** Historical (001D). Superseded figures: the huge-World RSS, build and destroy figures (§4 and §7) include harness-sized job scratch, and the ST1 gains (§3) assume threshold 8, which the game does not use. See `PERF-ENGINE-001-FINAL.md` §7.

Research / Draft / HOLD. Base: accepted main `2e8d81dd9`.
- **Native harness:** `tools/perf_engine/engine_bench.cpp`, llvm-mingw clang 23.1 `-O3 -DNDEBUG`,
  6 workers unless stated, on the owner's machine (Ryzen 5 5600X 6C/12T).
- **Arms:** **base** = main; **stack** = Wave v2 + EP1v2. The ST1 threshold change is measured
  separately.
- **Method:** arms are interleaved with rotating order (`tools/perf_engine/interleaved_matrix.py`);
  raw rows are in `matrices/*.jsonl`. Percentages are measured directly on each arm's own runs,
  never summed across benchmarks.

## 1. Actor-count scaling (Mixed2048, gameplay Water bundle)

| Actors | Cold p50, base → stack | Cold p99, base → stack | Settled p50, base → stack |
|---|---|---|---|
| 0 | 14.3 → 9.2 ms (−35%) | 19.4 → 13.8 | 5.88 → 5.11 ms (−13%, 6 repeats) |
| 1 | 24.7 → 8.3 (−67%) | 34.1 → 11.3 | 7.40 → 5.58 (−24%) |
| 2 | 32.5 → 9.4 (−71%) | 38.7 → 14.3 | 7.47 → 5.21 (−30%) |
| 5 | 33.0 → 9.1 (−72%) | 47.8 → 12.1 | 7.35 → 5.15 (−30%) |
| 10 | 34.8 → 9.7 (−72%) | 48.1 → 12.6 | 7.07 → 5.55 (−22%) |

**Actors no longer add a scaling cost with the stack.** Cold and settled ticks are nearly flat
from 0 to 10 actors.
- **Fresh matched figures:** settled, five actors cost about the same as none (5.2–5.6 ms). The
  historical "9.3 ms against 4.7 ms" comparison came from different runs and is superseded.
- **No candidate needed:** a configured mask with zero occupied cells costs nothing, because the
  mask is inactive until a cell is occupied.
- **Status of W5:** no further actor-mask candidate was justified by these measurements.

## 2. Reactive, thermal and cascading workloads (new fixtures)

**Fixtures** (`react_*`) follow the owner's notes: Lava is the igniter and Coal, Oil, Gas, Plant
and Gunpowder carry fronts, since Wood barely burns and Fire is weak.
- **Scenes:** Acid corrosion and ignition; Lava–Water, steam and Ice condensation;
  heterogeneous combustion crossing chunk and core boundaries; layered Sodium, Gunpowder and
  Rocket; a compound scene; and the compound scene with the gameplay Water bundle.
- **Thermal field:** reserved for every reactive fixture.

**Results:**
- **Without Wave:** the stack is neutral (−3% to +7% on 2 repeats, within run noise). That is
  expected, because Wave v2 does not run without Wave, and EP1 only acts on wrap ticks.
- **With Wave** (`game_react_compound`): −10% at 1024 and −6% at 2048.
- **Heaviest fixture:** `react_combustion` 2048 takes 42 ms per tick and visits 1.5 M cells per
  tick. It parallelises from 44.3 ms (1 worker) to 8.3 ms (12 workers) at 1024.
- **Deferred-event counter:** 0 in these fixtures; they react without deferred events.
- **Allocation pressure:** chunk and temperature-field allocations still occur during ticks in
  the combustion, layered and compound scenes (4–22 per run). This is a lead for bounded
  pre-reservation.
- **Correctness:** the reactive compound shows identical 8-channel parity across parallel
  thresholds.

## 3. Small-world parallelism: ST1

**Worker sweep** (`matrices/mx-small.jsonl`, workers 1, 2, 3, 4, 6, 8 and 12): every 512² and
1024² workload scales with workers **except ordinary Water at 512²**. That one stays on one
thread at about 7 ms per tick at every worker count, because its phases have fewer than 8 jobs.

**Lowering the threshold** to 4 (patch `patch_st1_parallel_threshold.py`):

| Workload | Threshold 8 | Threshold 4 |
|---|---|---|
| Ordinary Water dam 512² | 6.9 ms p50, p99 11 ms | **2.7–3.7 ms p50, p99 3.7–5.0** (−50 to −60%) |
| PressureFlow dam 512² | 10.6 ms mean | **6.6 ms** (−38%) |
| Sand, Mixed, reactive 512²; Water and PF 1024² | | unchanged |

- **Thresholds 2 and 1:** no further gain.
- **Exact:** per-tick 8-channel traces are identical at thresholds 8, 4 and 1 (five cases,
  including moving bodies, drips and 12 workers), and PF 8 against 4.
- **Production:** the default is public (`WorldConfig` and the C API), and
  `docs/reference/configuration-reference.md` cites it.
- **Not done:** a work-estimate criterion in place of job count was not needed, because job
  count 4 captured the gain.

## 4. Large-world scalability (native harness only)

The Workbench graphical path supports up to 2048²; 3072² and 4096² are native-harness experiments
under the existing chunk capacity (`maximum_chunk_count` sized to the canvas). No production limit
was bypassed.

| Scene | 2048² | 3072² | 4096² |
|---|---|---|---|
| Mixed, base / stack p50 | 6.9 / 5.5 ms | 11.0 / 9.2 | 14.5 / 13.3 |
| Mixed + 5 actors, base / stack p50 | 10.8 / 5.7 | 15.4 / 9.1 | 21.5 / 14.1 |
| Mixed + 5 actors, p99 base / stack | 38 / 10.7 | 88 / 26 | **157 / 44** |
| Sand rain (activity grows with area) | 9.2 | 20.4 | 40.7 |
| Combustion (activity grows with area) | 42 | 93 | 168 |
| RSS for Mixed | 164 MB | 350 MB | 606 MB |

**Cost tracks activity, not canvas area.**
- **Settled landscape:** the settled landscape fixture costs 3–10 ms after 60 ticks only because
  its Sand crust is still sliding. After 1000 ticks, 2048² visits 1.9 k cells and takes
  **0.12 ms per tick**.
- **Workloads that grow with area:** Sand rain and combustion scale with their active cell count
  (visited cells per tick grow 4× from 2048 to 4096).
- **Remaining growth with area:**
  - Mixed with a fixed scene layout still grows with area. Its stamps scale with the side, so
    activity grows too.
  - Resident memory grows with the reserved area (about 0.6 GB at 4096 for Mixed).
  - p99 latency grows. The stack removes most of the cold and actor portion.

**What larger playable worlds would need:**
1. Keep inactive regions asleep: the engine already does this.
2. Bound cold-start work after spawns: done by Wave v2.
3. Reserve or lazily allocate resident chunk memory for very large canvases.
4. Address per-tick costs that are proportional to active area (PressureFlow and dense
   combustion), which are the next structural targets.

A fixed-size active region inside a growing static World is the next measurement to add.

## 5. Cumulative stack status

- **Measured directly:** actors (§1), reactive (§2) and scale (§4) compare main against the stack
  (Wave v2 + EP1v2).
- **ST1:** measured separately on small worlds.
- **L1:** a scheduling change measured in game (001C).
- **Not yet done:** a single combined graphical build (Wave v2 + EP1v2 + ST1 + L1).

## Rejected or neutral in 001D

- **W5 actor-mask candidate:** not pursued, because there is no residual actor cost in fresh
  matched measurements.
- **Thresholds 2 and 1:** no gain beyond 4.

## 6. Combined graphical build (measured directly)

**Arms:**
- **Combined:** `dll-full` `879561c3` (Wave v2 + EP1v2 + ST1 + L1 standalone) with app `e36285c2`.
- **Main:** pristine `dll-base` `f1a1420e` with app `2e8d81dd9`.
- **Runs:** Mixed2048 twice per arm in alternating order (two 12 s spawn windows each), and
  Wave512 once per arm (three windows). Evidence: `graphical-combined-full.jsonl`.

| Mixed2048 | Main | Combined |
|---|---|---|
| Cold (0–3 s) physics steps/s | 37.2–38.2 | **57.0–58.0** |
| Cold native ticks/s | 17.2–17.7 | **40.5–50.0** |
| Cold tick p50 / p95 / max | 33.6–34.3 / 38.3–38.8 / 39–50 ms | **11.0–11.8 / 12.7–14.1 / 26–28 ms** |
| Settled (6–12 s) physics steps/s | 56.7–59.7 | **59.9–60.0** |
| Settled native ticks/s | 49.6–54.8 | **59.6–59.7** |
| Settled tick p50 / p95 | 9.7–10.2 / 11.3–12.7 ms | **7.1–7.4 / 8.1–8.2 ms (−28%)** |
| Whole-process CPU (cores) | 2.11–2.42 | 1.93–2.13 |
| Peak RSS | 954–958 MB | 990–1054 MB |

| Wave512 | Main | Combined |
|---|---|---|
| Cold tick p50 / max | 3.22 / 6.69 ms | 2.21 / 3.40 ms |
| Settled tick p50 / p95 | 2.73 / 3.33 ms | **1.96 / 2.35 ms (−28%)** |
| CPU | 1.20 cores | 1.09 cores |

Every arm held about 60 draws/s, with 0.1–0.3 draw gaps over 33 ms per second.

**Peak RSS** in game is 4–10% higher for the combined build. Headless native RSS is identical for
base and stack (172 MB at Mixed2048 with actors), so this is not native storage. It is
unattributed; a plausible cause is allocator high-water from about twice as many native ticks and
publications in the same window. To be investigated with the host-allocation work.

## 7. Huge Worlds (owner request; native harness only, not Workbench support)

**Fixed-activity islands** (`island`: a static Stone floor plus N identical 512² active islands
with Sand, ordinary Water and a Lava/Coal fire). Raw rows: `matrices/mx-huge.jsonl`.

| World | Resident | 1 island, base mean | 4 islands, base p50 | Mixed + 5 actors p50, base → stack |
|---|---|---|---|---|
| 2048² | 0.12 GB | 2.9 ms | 8.4 ms | 33 → **9.5 ms** |
| 4096² | 0.43 GB | 3.7 | 7.4 | 137 → **35.5** |
| 6144² | 0.94 GB | 2.8 | 7.5 | 314 → **89** |
| 8192² | 1.64 GB | 3.2–4.3 | 11.3 | 699 → **167** |
| 16384² | 6.4 GB | 4.1–11.7 | 22.2 | — |
| 24576² | 11.9 GB | — | 25.3 | — |

**Dense combustion** (`react_combustion`, single run each): 6144² base 572 / stack 599 ms;
8192² base 1024 / stack 677 ms.

**Scaling law.**
- **Active work:** costs follow active cells.
- **Per resident chunk:** two serial owner-thread loops in `begin_tick` and `finish_tick` visit
  every resident chunk and activity block each tick. In the 16384² single-island profile they
  are 44% of all samples.

**LW1 + LW2: exact per-chunk bookkeeping skips** (patches `patch_lw1_finish_tick_skip.py` and
`patch_lw2_begin_tick_skip.py`).
- **LW1** (`finish_tick`): an inactive chunk skips its block loop. This is safe because every
  activation also marks its chunk (audited: world wake paths, owner-side merge of PressureFlow row
  wakes, deserialization).
- **LW2** (`begin_tick`): skips chunks that are inactive, unchanged, have no region transition
  and no due scheduled wake.
  - It keeps a conservative per-chunk earliest-due bound. The bound is lowered at both
    wake-scheduling writers, recomputed on every full pass, and forced at restore.
- **Verify modes:** `CYBERSAND_LW1_VERIFY` and `CYBERSAND_LW2_VERIFY` terminate on any violation.
- **Exactness:** 8-channel parity in 8 cases, including region clipping, 600–800-tick sleep and
  wake cycles, reactive scenes, PressureFlow and moving actors. The verify builds never fired.

**Measured** (stack + LW1 + LW2 against main, 1 island, 2 runs each):

| World | Main (mean / p99) | Stack + LW1 + LW2 (mean / p99) |
|---|---|---|
| 16384² | 4.08 / 6.40 ms | **2.97 / 3.78 ms** |
| 8192² | 3.20 / 6.71 ms | **2.75 / 4.17 ms** |

**24576², 4 islands (0.6 G cells, 11.9 GB resident):** main 25.3 ms per tick against
**10.8 ms (−57%, about 93 ticks/s)**.

**32768²** is estimated at about 21 GB resident (linear in cells); it was not run with 26.6 GB free
on a desktop in use.

**New lead:** destroying a 24576² World takes **12 s**, and building it 3 s. Deallocating many
chunk allocations is a candidate for bulk or arena storage at very large sizes.
