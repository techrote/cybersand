# PERF-ENGINE-001E: gigapixel scalability, World lifecycle and cumulative optimisation (30 November 2026)

> **Status (closure, 30 Nov 2026):** Current measurements. The canonical synthesis is `PERF-ENGINE-001-FINAL.md`.

Research / Draft / HOLD. Base is accepted main `2e8d81dd9`. Patches are in `patches/`.
**Harness:** `tools/perf_engine/`, built with llvm-mingw clang 23.1 `-O3` (Windows, as the
GDExtension) and WSL g++ 13.3 (profiling and sanitizers). These are local builds, not CI
custody. Native-harness results are not graphical claims: the game window remains 2048².

## 1. Harness corrections found this round (affect earlier 001D numbers)

**Per-core job scratch.** `engine_bench` set `active_core_capacity` to every scheduling core of
the canvas (`(side/128 + 2)² × 16`).
- **Cost:** the World pre-allocates one `JobResult` (about 10 KB: `JobEffects` with its fixed
  touched-chunk and discovery report arrays) per slot at construction.
- **Scale:** at 16384² that is 270 K slots = **2.77 GB before any chunk exists** (a World with
  128 chunks measured 2.77 GB). At 24576² it is about 6 GB of the 11.9 GB reported in 001D.
- **Consequence:** 001D's huge-world RSS, build and destroy figures include this harness-chosen
  scratch. Tick times are unaffected.
- **The game** sizes it as `max(1024, 4 × maximum_chunk_count)` (Workbench: 1,296 slots at
  2048², about 13 MB) or the `native_active_core_capacity` setting (≤ 1024).
- **001E runs** set `ENGINE_BENCH_CORES` (bounded; a tick that would exceed it fails
  explicitly, and none did).

**Parallel job threshold.** Every game host (`CyberNativeCellWorld` play World and Workbench)
already sets `parallel_job_threshold = 2`. The harness used the library default 8, so 001D's
small-world "main" numbers were slower than the game would be. 001E game-faithful matrices set
`ENGINE_BENCH_PJT=2` in both arms. See §4 for what this means for ST1.

**Temperature reservation.** The `island` and `react_*` fixtures reserved temperature fields
over the whole canvas (32 KB per chunk). `ENGINE_BENCH_TEMP=islands` reserves them only around
the islands; other chunks allocate on demand, as in play.

## 2. World lifecycle (construction, memory, destruction)

`tools/perf_engine/lifecycle_probe.cpp` times each phase and reads RSS after it: construct,
`reserve_region`, `reserve_temperature_region`, paint, ticks and destroy.

**Resident storage** with bounded scratch (`--cores 4096`, Windows clang build):

| Canvas | Chunks | Cells only | With temperature |
|---|---|---|---|
| 8192² | 4,096 | 561 MB | 689 MB |
| 12288² | 9,216 | 1.20 GB | 1.49 GB |
| 16384² | 16,384 | 2.10 GB | 2.62 GB |
| 24576² | 36,864 | 4.68 GB | 5.83 GB |

The cell is 8 bytes (`PrecisionStorage`), so a chunk is 128 KB of cells, plus 32 KB of
temperature when reserved. The engine's own accounting (`current_resident_storage_bytes`)
agrees with RSS within 1%.

**Destruction was superlinear on Windows.** `World::~World` was defaulted, so the chunk map freed
its tens of thousands of 128 KB and 32 KB blocks in hash-bucket order:

| Canvas, with temperature | Destroy (main) | Linux glibc |
|---|---|---|
| 12288² | 0.46 s | |
| 16384² | 1.7–1.9 s | 0.27 s |
| 24576² | 9.5 s | |

**LC1** (`patch_lc1_destroy_order.py`): the destructor releases chunks highest address first,
then destroys members as before. Destruction has no simulation effect, the memory returned is
the same, and the patch falls back to the default order if its small pointer list cannot be
allocated.

| Destroy, Windows | Main | LC1 |
|---|---|---|
| 16384², with temperature | 1.76–1.91 s | **0.35–0.45 s** (−77%) |
| 16384², cells only | 0.53 s | **0.25 s** |
| 24576², with temperature | 9.5 s | **1.66 s** (−83%) |

Other orders tried: temperatures first gave 0.73–0.80 s; temperatures then cells in map order
gave 0.72 s.

**Construction:** `reserve_region` costs about 37 µs per chunk (16384²: 0.6 s; 24576²:
1.3–2.0 s). It is dominated by first-touch page commits of the 128 KB cell arrays. No exact
saving large enough to pursue was found.

## 3. Cumulative build and qualification

**Cumulative build:** Wave v2 (W1, W2v2, W3, W4v2), EP1v2, LW1, LW2, LW3, LC1 and PF2 on main.
ST1 is excluded (§4). L1 is host-side and not in the native harness.

**Differential oracle** (`oracle-001e-cumulative.jsonl`; `wave_oracle.py --set all`):
- **Result:** 104/104 comparisons identical on all 8 channels every tick from construction.
- **Cases:** 47, plus worker variants 1, 2, 3 and 12. The verify build (every candidate's
  verify mode) also exits 0 with identical hashes.
- **Coverage:**
  - The 22 001D Wave cases.
  - Islands with 800-tick sleep and wake, region clips and `SLEEP_AFTER=1`.
  - Ordinary Water, sand, PressureFlow (open dam 512–2048, sealed gas rooms, PF_Gas on and
    off, reference, cached and cached_dormant, bodies, region).
  - All reactive fixtures, Brine inertial, and `react_blast` with 8 and 32 queued explosions per
    tick.
- **Without LW3 and PF2:** the six-candidate stack scored 87/87
  (`oracle-001e-six-candidates.jsonl`). PF2 alone scored 22/22 (`oracle-001e-pf2.jsonl`).

**CI native families** (`suites/families-001e.txt`; `tools/perf_engine/family_suites.sh`,
equivalent to the CI tsan, native-normal, asan-ubsan, soliding-normal and soliding-asan
suites). Main, LC1, LW1+LW2+LW3 with all three verify modes, and PF2 with its verify mode all
pass every family.

**Extremes regressions** on the cumulative build: see `suites/extremes-001e.txt`.

## 4. ST1 re-evaluated: no game effect, recommend keeping the default

The game sets `parallel_job_threshold = 2` for every World it creates. ST1 only changes the
library default, which is also part of liquid-run receipt identity and persistent-area execution
claims. Full reasoning is in `handover-001E-production-candidates.md` §D. The 001E matrices run
both arms at threshold 2 (`ENGINE_BENCH_PJT=2`).

## 5. Timing matrices (cumulative against main, game-faithful threshold 2)

**Method:** interleaved, rotating order, 2–3 repeats (`matrices/mx-001e-*.jsonl`;
`tools/perf_engine/matrix_summary.py`). Repeat-to-repeat spread is about 4–6% (median) and up to
20%, because the desktop was in use. Differences under about 10% are not resolved unless stated.

**Actors, Mixed2048:**

| Bodies | Cold p50, main → cum | Settled p50, main → cum |
|---|---|---|
| 0 | 18.5 → 9.8 ms (−47%) | 6.7 → 6.5 ms |
| 1 | 28.3 → 10.6 ms (−63%) | 7.7 → 6.1 ms (−21%) |
| 2 | 39.7 → 10.8 ms (−73%) | 7.0 → 6.4 ms |
| 5 | 39.8 → 11.9 ms (−70%) | 6.9 → 5.2 ms (−25%) |
| 10 | 39.6 → 12.9 ms (−68%) | 7.3 → 5.2 ms (−28%) |

**Gigapixel** (fixed activity islands, bounded scratch, island-only temperature):

| Canvas, islands | Main p50 / p99 | Cum p50 / p99 | Destroy, main → cum | RSS |
|---|---|---|---|---|
| 8192², 1 | 3.07 / 4.67 ms | **2.76 / 4.16** | 75 → 44 ms | 0.65 GB |
| 16384², 1 | 6.36 / 9.49 | **4.18 / 6.75** (−34%) | 736 → 256 ms | 2.26 GB |
| 16384², 4 | 13.5 / 23.4 | **8.65 / 13.8** (−36%) | 842 → 248 ms | 2.27 GB |
| 24576², 1 | 20.7 / 29.4 | **4.58 / 6.24** (−78%, about 218 ticks/s) | 3.6 → 0.95 s | 4.79 GB |
| 24576², 4 | 27.5 / 40.3 | **9.65 / 14.0** (−65%) | 3.5 → 0.90 s | 4.80 GB |
| 24576², 16 | 48.3 / 66.9 | **33.6 / 50.5** (−30%) | 3.4 → 0.76 s | 4.80 GB |

Build time is unchanged: 0.2 s at 8192², 0.7–1.1 s at 16384² and 1.4–1.6 s at 24576².

**Activity density at a fixed 16384²** (1 to 64 islands; `all6` = the six candidates without LW3
and PF2):

| Islands | Active chunks | Main p50 | all6 | Cum |
|---|---|---|---|---|
| 1 | 18 | 6.72 | 4.51 | **4.37** (−35%) |
| 4 | 67 | 13.4 | 9.36 | **8.44** (−37%) |
| 16 | 248 | 41.7 | 37.3 | **34.3** (−18%) |
| 36 | 551 | 93.9 | 76.9 | **74.8** (−20%), p99 197 → 125 |
| 64 | 959 | 159 | 134 | **126** (−21%) |

- **Scaling:** cost follows active work, not canvas area. With 1 island, 8192² and 24576² differ
  by 1.8 ms in the cumulative build, against 17.6 ms on main.
- **LW3** adds about 3–8% over all6 at 16384².

**Throughput:** cells moved per tick are identical between arms (exact). The density sweep runs
from 18 K to 1.22 M moved cells per tick.

**PressureFlow** (`mx-001e-pf.jsonl`; pf_dam 512–2048 and pf_sealed 1024; gas on and off;
reference and cached_dormant):
- **Cumulative and PF2 alone:** within ±10% of main in every cell, with no consistent direction.
  PF2's profiled lookup saving (find_chunk at 12.6% of g++ samples) does not show up as wall
  time in the clang build.
- **Gas cost** (main, 1024²): gas on costs 26% more than off on the open dam (16.7 vs 13.2 ms)
  and 26% on sealed rooms (47.6 vs 37.8 ms).
- **cached_dormant** is not faster than reference in these dynamic scenes.

**Reactive, deferred events and small Worlds:** neutral within noise in both directions.
- **Rechecks** (5 repeats): sand_rain 1024 at 1 worker −0%; water_dam 512 at 1 worker +1%;
  sand_rain 1024 at 6 workers −7%.
- **Combustion at 1024², 12 workers:** 10 alternating repeats give a minimum of 7.24 against
  7.37 ms and a median of 7.80 against 8.07 ms (`matrices/ab-001e-combustion12.txt`). A cost of
  up to 2–4% is not excluded; it was not attributed to a single candidate in a disturbed bisect.

## 6. Deferred-event stress fixture

**Why a new fixture:** `TickStats::deferred_events` counts only host-queued explosions
(`World::queue_explosion`). Material reactions never use that queue, which is why every reactive
fixture recorded 0.

**`react_blast`** with `--blasts N` queues N explosions per tick:
- deterministic positions, a third of them snapped onto chunk seams;
- radius 3–24 and collapse strength 64–191;
- applied to a destructible scene (a Wall lattice that collapses to granular Stone, Sand and Coal
  bands, a Water basin and Gunpowder pockets).

| | Result |
|---|---|
| Counted (refused) | N per tick (0 refused) up to 64 per tick, within the default capacity of 1,024 |
| Exactness | Identical across builds (oracle cases `blast1024_8`, `blast2048_32` at 12 workers) |
| Cost at 1024² / 2048² | 4.8–5.4 / 11.8–14.1 ms per tick |

The cost does not rise with N, because the scene burns down faster under more blasts.

## 7. Reactive mid-tick allocations

The 16 tick-time allocations in `react_combustion` (8 chunks plus 8 temperature fields) come
from the fixture's open ceiling. Smoke and Gas rise past y = 0 into non-reserved space, and the
engine allocates on demand and counts it as designed. The other reactive fixtures allocate
nothing mid-tick. This is a fixture boundary effect, not engine waste.

## 8. L1: CPU cost, handle lifetime, isolated GDScript

**Poll probe** (`tools/perf_engine/poll_cpu_probe.cpp`; Windows, the L1 wait reproduced
natively):

| Wait | Wakeups/s | Mean wait | CPU (% of one core) |
|---|---|---|---|
| `sleep_for(250 µs)`, as `OS.delay_usec` does | 63 | 15.9 ms | ≤ 1.3 |
| L1 at 250 µs | 1,526 | 0.66 ms | 0.6 |
| L1 at 100 µs | 1,318 | 0.76 ms | 0.3 |

- **Timer state during the sleep row:** coarse (lapsed), so each sleep took a full 15.6 ms tick.
- **Measurement limit:** CPU figures are at the resolution limit of `GetProcessTimes`. L1's
  continuous polling costs under 1% of one core.
- **Handle lifetime:** 2,000 thread lifetimes performing L1 waits left the process handle count
  unchanged (51 → 51), so the RAII `CloseHandle` works.

**85 GDScript tests with per-test isolated user data** (`suites/gdscript-85-isolated-001e.txt`;
fresh APPDATA/LOCALAPPDATA per test, forward and reversed order):
- Main reversed, L1 forward and L1 reversed are identical: the same 7 pre-existing apparatus
  failures, and no order dependence.
- The two 001D discrepancies (`flatten_owner_failure` and `sample_idle`) do not occur with
  isolation, so they were user-data contamination.
- Main's forward run overlapped heavy oracle and sanitizer load. Three timing tests
  (`native_rendezvous` ×2 and `physics_play`) failed there only.
- **Pending:** recording-off graphical witnesses.

## 9. Gigapixel memory and 32768²

**Revised estimate:** with bounded scratch and island-only temperature, 32768² needs about
8.7 GB (1.07 G cells × 8 B plus chunk overhead), not 21 GB. No reboot is required.

**Not run:** 14.6 GB was free (13.4 GB commit) with the desktop in use. It runs when at least
16 GB is free, one process at a time, aborting below 4 GB free.

**Memory lead (not implemented):** a `JobResult` slot is about 10 KB, dominated by fixed discovery
report arrays that only settled discovery uses.
- **Cost under the game's formula** (`4 × chunks` slots): about 40 KB of scratch per chunk.
- **Option:** allocate the discovery arrays only when discovery is enabled. This would roughly
  halve the scratch. It is exact, but touches `JobEffects` plumbing.

## 10. Leads and open items

- **PressureFlow gas topology:**
  - **Cost:** `resolve_gas_topology` is serial on the owner thread and about 75% of owner
    samples with gas on in sealed scenes, proportional to the sealed gas volume. The BFS already
    caches its chunk.
  - **Option:** incremental topology, recomputing only compartments whose cells changed. This is
    a structural redesign needing its own exactness programme.
- **32768²** once memory allows (§9).
- **The possible 2–4% on 12-worker combustion** (§5).
- **L1 recording-off witnesses, and the 4–10% graphical RSS investigation** at matched tick
  counts.
- **PF2:** exact, but no measured wall-time gain. Keep it as optional; do not prioritise it.
