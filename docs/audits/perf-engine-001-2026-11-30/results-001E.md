# PERF-ENGINE-001E: gigapixel scalability, World lifecycle and cumulative optimisation (30 November 2026)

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
