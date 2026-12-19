# PERF-ENGINE-001E: production-candidate handover packages, part 2 (30 November 2026)

> **Status (closure, 30 Nov 2026):** Current. Final dispositions: `PERF-ENGINE-001-FINAL.md` §3 (ST1 rejected; PF2 not landed for performance).

Research / Draft / HOLD. This continues `handover-001D-production-candidates.md` (A: Wave v2;
B: L1; C: EP1v2) against accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
- **Form:** every candidate is a patch script that asserts unique anchors, changes nothing
  else, and applies with `python <patch> <tree>`.
- **Builds:** local clang 23.1 (GDExtension compile line) and WSL g++ 13.3 builds; no CI
  custody, no frozen branch touched and no runtime published.

| Id | Patch | Depends on | Touches | Effect |
|---|---|---|---|---|
| D | `patch_st1_parallel_threshold.py` | — | `world.hpp` default | **Recommend not landing** (see D) |
| E1 | `patch_lw1_finish_tick_skip.py` | — | `World::finish_tick` | large sparse Worlds |
| E2 | `patch_lw2_begin_tick_skip.py` | E1 (anchor order) | `begin_tick`, wake writers, restore | large sparse Worlds |
| E3 | `patch_lw3_resident_order.py` | E1 + E2 | owner chunk loops, `world.hpp` | large sparse Worlds |
| F | `patch_lc1_destroy_order.py` | — | `World::~World` | World destruction (Windows) |
| G | `patch_pf2_local_lookup.py` | — | `update_water_pressure` | PressureFlow Water kernel |

## D. ST1 (`parallel_job_threshold` default 8 → 4): recommendation is do not land

**Finding (001E).** The game never uses the default. `CyberNativeCellWorld` sets
`parallel_job_threshold = 2` for both the play World and every Workbench World
(`godot/native_extension/cyber_native_cell_world.cpp`), and persistent-area continuation
copies the host's value. ST1's measured gains (Water 512² −50 to −60%, PressureFlow 512² −38%)
were against the library default 8 in the native harness. The game already runs at 2, which
001D measured as no better than 4.

**Compatibility costs of changing the default:**
- The value is part of the liquid-run receipt identity (`liquid_run_receipt.hpp` hashes
  `parallel_job_threshold`), so receipts for default-config Worlds would change identity.
- It is a field of persistent-area execution claims (`validate_execution_claim`).
- It is exposed through the C API config and documented in
  `docs/reference/configuration-reference.md`.

**Recommendation (owner decision):** keep the default at 8. There is no game benefit. Native
tools and benchmarks that want game-faithful scheduling should set 2, as `engine_bench` now
can with `ENGINE_BENCH_PJT=2`.
- **To adopt anyway:** apply the patch, update the configuration reference, and re-baseline any
  stored receipts made with the default config.

## E. LW1 + LW2 + LW3: exact per-chunk bookkeeping for large sparse Worlds

**Patches,** applied in order: `patch_lw1_finish_tick_skip.py`, `patch_lw2_begin_tick_skip.py`,
then `patch_lw3_resident_order.py`. LW1 alone is a valid subset, and so is LW1 + LW2.

**Changes:**
- **LW1:** in `finish_tick`, an inactive chunk skips its block loop.
- **LW2:** in `begin_tick`, skips a chunk that is inactive, unchanged, outside any region
  transition, and has no due scheduled wake. It keeps a conservative per-chunk lower bound,
  `earliest_due`.
- **LW3:** the three per-resident-chunk owner loops walk a dense `(coord, Chunk*)` vector held
  in the map's own iteration order, rebuilt whenever membership or buckets may change (insert,
  reserve, clear).

**Audit of derived-summary writers (001E).** Every site that sets `block.active`,
`block.changed_this_tick` or `next_interaction_tick` either sets the chunk's `active` flag or
lowers `earliest_due`:
- `world.cpp` activation sites: wake paths, `wake_cell_neighborhood`, owner and job-effects
  merges, region transitions.
- PressureFlow deferred row wakes: the chunk flag is set at the owner merge before the next
  `finish_tick`.
- Wave wakes (`world_wave.inc`).
- Deserialization (`world_pressure.inc` restore recomputes `active` and forces
  `earliest_due = 1`).

Paused or out-of-region due blocks keep `earliest_due ≤ tick`, so their chunk is always processed
(conservative, never skipped). Chunk creation starts with no due wake; eviction and clear
rebuild the LW3 order.

**Verify modes:** `CYBERSAND_LW1_VERIFY`, `CYBERSAND_LW2_VERIFY` and `CYBERSAND_LW3_VERIFY`
terminate on any violation: an active block in a skipped chunk, a due or changed block in a
skipped chunk, or an order mismatch against the map.

**Qualification:**
- **Differential oracle:** the cumulative build against main matches on 8 channels every tick
  from construction in all 104 comparisons (47 cases plus worker variants 1–12), with the
  verify build. Cases include:
  - Sleep and wake cycles over 800 ticks and `ENGINE_BENCH_SLEEP_AFTER=1`.
  - Region clipping, reactive scenes, deferred explosions and PressureFlow.
  - Moving and relocated actor masks, and epoch wraps.
- **CI native families** with the verify modes on: aggregate tests, ASan/UBSan, TSan and the
  soliding (activity/discovery) suites, plain and sanitized. Results are in
  `suites/families-001e.txt`.
- **Save/restore:** the aggregate tests' snapshot round trips (`test_world`, `test_lcb_pressure`,
  `test_water_inertial`) pass with the verify modes on; restore forces a full pass.
  `test_persistent_area_continuation` (a separate Makefile target) was **not** run, so it is a
  production gate.
- **Sparse coordinate extremes:** LW changes no coordinate arithmetic; `epoch_wrap_sparse` and
  `wave_mask_extremes` run under the cumulative build.

**Measured** (cumulative build against main, results-001E §5):

| World | Main p50 | Cumulative p50 |
|---|---|---|
| 24576², 1 island | 20.7 ms | 4.6 ms (−78%) |
| 16384², 1 island | 6.4 ms | 4.2 ms (−34%) |

LW3 alone adds 3–8% over LW1+LW2 at 16384².

## F. LC1: World destruction order

**Patch:** `patch_lc1_destroy_order.py`, which touches only `World::~World` (previously
`= default`).

**Change:** releases chunks highest address first, then default member destruction. If the
pointer list cannot be allocated, it falls back to the default order.

**Measured:** Windows destruction falls from 9.5 s to 1.66 s at 24576² with temperature fields,
and from 1.8 s to 0.4 s at 16384². Linux was already linear.

**Qualification:** destruction has no simulation-visible effect. CI native families pass under
ASan/UBSan and TSan, and the cumulative oracle passes (Worlds are destroyed at every case end).

## G. PF2: same-chunk lookups in PressureFlow

**Patch:** `patch_pf2_local_lookup.py`.
- `update_water_pressure`: the source chunk is resolved once, and same-chunk `ref()` and
  material reads reuse it.
- `pressure_lateral_gradient`: same-row samples in the source chunk reuse `self`.

Every lookup returns the pointer `find_chunk` would return; `CYBERSAND_PF2_VERIFY` asserts this
at each use.

**Qualification:** 22/22 oracle comparisons on 10 PressureFlow cases:
- the open dam at 512–2048;
- sealed gas rooms with PF_Gas on and off;
- the reference, cached and cached_dormant variants;
- moving bodies with drips, and region clipping;
- worker counts 1 and 6.

Also verify build clean and CI native families with verify on.

**Measured:** no resolved wall-time gain in the clang build (within ±10% noise on 16
PressureFlow cells, gas on and off; results-001E §5). It is low priority and optional.
