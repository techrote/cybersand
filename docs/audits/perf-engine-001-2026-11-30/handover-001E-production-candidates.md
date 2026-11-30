# PERF-ENGINE-001E: production-candidate handover packages, part 2 (30 November 2026)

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
