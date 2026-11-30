# Reviewed World source transition: exact zero-run physical fingerprint

Draft PR #800 (WB800-06A), source `6fedc4f448fa4bd11c0ff5a3ba445af3d133c2ab`, with
its permanent regression in `e59960aae13cb414369b8287d8a9d7e070f704cc`. This record
admits only the three protected native source transitions below. It is not runtime
qualification, CI custody or merge acceptance. The research that selected the change
is [WB800-05](2026-11-29-wb800-05-fingerprint-admission-research.md).

| Protected file | From LF SHA-256 | To LF SHA-256 |
|---|---|---|
| `native/src/world.cpp` | `d1652272d189640aa7af647a9bb2f521746a6f94edc4aec99616a36c68ce4dc3` | `ef6923075e79557dee0d070d75acf6ef2406b12a72c5d4a90152067d7974327a` |
| `native/src/world_pressure.inc` | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` | `96a5a9b0de19509d0719dfc831131fb515835e0001852d57854ab1a95d022a85` |
| `native/src/world_quantity.inc` | `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489` | `7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97` |

## Change

Only the arithmetic used to evaluate `World::physical_state_hash()` and
`World::liquid_comparison_hash()` changes. Every digest is identical.

1. **One stream, two sinks.** `physical_state_hash_impl` becomes a member template
   over a sink. Its body, the canonical byte stream, is unchanged: initial value
   `1469598103934665603` (the code's own constant, not the textbook FNV offset
   basis), prime `1099511628211`, hash versions, both projection domains, ordering,
   little-endian two's-complement integer encoding and every conditional contribution.
   - `std::uint64_t` sink: the original serial per-byte `hash_byte`/`hash_integer`
     helpers, byte for byte. Retained as `World::physical_state_hash_oracle`, a
     private regression oracle that no production caller uses.
   - `ZeroRunFnv1a` sink (new `native/include/cybersand/fnv_zero_run.hpp`), used by
     both public entry points.
2. **Exact zero runs.** For FNV-1a a zero byte is `hash *= prime`, so n zero bytes
   equal `hash *= prime^n mod 2^64` in well-defined unsigned arithmetic.
   `ZeroRunFnv1a` counts pending zero bytes and applies them before the next non-zero
   byte and before `value()` returns: a 65-entry power table, and binary powering
   (`prime^(2^k)`) for longer runs. An integer stops at its highest non-zero byte and
   adds the remaining high-order zero bytes to the pending count.
3. **All-zero Wave cells.** In the `ZeroRunFnv1a` instantiation only, a Wave cell
   whose `flux`, `weight` and `meta` are all zero adds
   `sizeof(flux) + sizeof(weight) + sizeof(meta)` (9) pending zeros instead of
   visiting each byte. The oracle instantiation still walks every byte.
4. **Helpers.** `QuantityHashWriter` (`world_quantity.inc`) and
   `hash_wave_discharge` (`world_wave.inc`, not protected) take the sink as a
   template parameter. Their bytes are unchanged; the other Wave state hash still
   instantiates them with `std::uint64_t`.

No hash caching, revision shortcut, new identity algorithm, retained-World
fingerprint change or commit-guard change is introduced. No movement, chemistry,
thermal, scheduling, Water, quantity, persistence or material-identity behavior
changes.

## Qualification

**Permanent regression (`e59960aae`).** `Makefile` defines
`CYBERSAND_PHYSICAL_HASH_ORACLE` for exactly seven targets:
- `build/tests`, `build/tests_sanitized` and `build/tests_tsan`;
- `build/test_wave_flow` and `build/test_wave_flow_sanitized`;
- `build/test_wave_spill` and `build/test_wave_spill_sanitized`.

Since `8dee4e041` (WB800-06B), the hosted MSVC qualification
(`pf-gas-exact-windows-native.yml`) and the developer `build_windows_msvc.bat` test
build define it too. Inside these builds every production `physical_state_hash()` and
`liquid_comparison_hash()` evaluation is recomputed by the oracle, and any difference
aborts.

The other native test binaries do not define it. They still exercise the production
hash against their own frozen expectations:
- Wave thread-sanitizer, Wave empty-derived, task-completion, soliding, worldgen,
  persistent-worker-pool, the standalone showcase and probe binaries;
- the historical PF522 comparative MSVC script.

Production builds (GDExtension, `build/benchmark`, the shared library,
`build_windows_msvc.bat` benchmark/DLL) and the throughput benchmark below never
define it. The new
`WB800-06A exact zero-run physical hash oracle` test adds:
- **`ZeroRunFnv1a` against an independent serial FNV-1a written in the test.** It
  covers `prime^n` for n = 0–4096, 65,536, 1,000,003, 42,000,000 and 2^64 − 1, and
  every zero-run length 0–300 framed by stream start, non-zero bytes and the final
  flush. It also covers a ten-million-byte run, repeated and mid-stream `value()`,
  and every integer width signed and unsigned: limits, −1, −2, single-byte patterns,
  sparse random values and a 50,000-step mixed-width stream.
- **World fixtures against the oracle, physical plus both projections.** It
  covers:
  - empty Worlds;
  - sparse Worlds with negative coordinates across chunk seams;
  - signed temperatures (minimum, maximum, −273) and an Empty cell at non-ambient
    temperature;
  - dense 256 × 256 mixed Worlds;
  - a pressure plus signed-vertical inertial World with seeded signed velocity and
    accumulators;
  - Wave and Wave + spill + ballistic Worlds before ticks and at six checkpoints,
    requiring a non-zero Wave flux sidecar.

  Each fixture runs with 1 and 4 workers (2 for pressure).

| Build (WSL Ubuntu 24.04 g++ 13.3 unless stated) | Result |
|---|---|
| `build/tests` (−O0) | 197 tests passed; 37,090 production hashes oracle-checked by the end of the new test, 129 direct World comparisons |
| `build/tests_sanitized` (ASan/UBSan, `halt_on_error=1`) | 197 tests passed, same counts |
| `test_wave_flow`, `test_wave_spill` with the oracle | 34 / 47 tests, 0 failures |
| 32-bit i686 Windows (llvm-mingw clang 23.1, PE32 under WoW64, oracle on) | 197 tests passed, same counts |

Re-run from the committed review head (`git archive` of the transition commit,
including the exit-time total report): `build/tests` and `build/tests_sanitized` each
pass 197 tests and report **40,019 production hashes compared with the per-byte
oracle in the run, 0 differences**. The 39,890-comparison dual-check of the WB800-05
prototype remains as prior evidence.

**Godot (headless Godot 4.7 stable).** The local GDExtension was built from
`e59960aae` with llvm-mingw clang 23.1 and a local godot-cpp, so it is not CI
custody (SHA-256 `1c6ffc1dbbb1f8209a48d47c60d7f73a8d33492c9baf13595e42149373571508`).
All 18 suites listed below pass. They include pinned physical-hash goldens, CYPS
save/restore hash continuation and the prepared/commit transaction.

| Suite | Result |
|---|---|
| `test_liquid_physical_transaction` | 119 assertions, 0 failures |
| `test_prepared_admission_diagnostics` | 201 assertions, 0 failures |
| `test_lcb_pressure_reference` (includes `default_goldens` and `physical_state_hash`) | 1934 assertions, 0 failures |
| `test_lcb_inertial_adapter` (includes CYPS continuation) | 10192 assertions, 0 failures |
| `test_liquid_solver_policy` (includes restore hash continuation) | 642 assertions, 0 failures |
| `test_liquid_default_demo_preparation` | 167 assertions, 0 failures |
| `test_liquid_sampled_preparation` | 71 assertions, 0 failures |
| `test_liquid_prepared_host` | 72 assertions, 0 failures |
| `test_liquid_physical_preparation` | 32 assertions, 0 failures |
| `test_liquid_owner_observation` | 29 assertions, 0 failures |
| `test_liquid_comparison_ui` | 116 assertions, 0 failures |
| `test_liquid_desktop_default_host` | 86 assertions, 0 failures |
| `test_liquid_tower_host` | 41 assertions, 0 failures |
| `test_liquid_water_feel_host` | 76 assertions, 0 failures |
| `test_hard_surface_incremental_packet` | 477 checks passed |
| `test_workbench_rectangles_memo` | 22 checks, 0 failures |
| `test_native_sha256_paths` | 75 assertions, 0 failures |
| `test_failed_world_status_survives` | 215 checks, 0 failures |

**Cross-build digests.** The benchmark below was built from the pre-change tree
(`68f08f808`) and from the new source. Every physical and quiescent digest is
identical:
- Mixed2048 fixture + Wave: `dc603e6fb9fd9a70` / `33397c06fc8b8c24`.
- The same World after 20 ticks: `cdca6de75029c735` / `99ac51572ccc089d`.
- Mixed2048 without Wave: `1d934700e06ad85f` / `ab84a8172c4ba609`.
- Dense synthetic 1.52 M cells: `8a995a56c5388079` / `783ce61a34183d19`.
- Dense synthetic + Wave: `d72938c641459b40` / `c652b19603a6c1f6`.

## Throughput

The benchmark is scratch-only (`hash_bench06.cpp` in the session notes
`wb800-05-prototypes/` folder). It reports the median of 11 `physical_state_hash()`
calls in milliseconds; the Worlds are built with `PreparedWorldBuilder`; the CPU is a
Ryzen 5 5600X. "Original" is the pre-change build; "oracle" is the retained per-byte
instantiation in the new build.

| World | clang 23.1 −O3 original | clang new | clang oracle | g++ 13.3 −O3 original | g++ new |
|---|---:|---:|---:|---:|---:|
| Mixed2048 fixture + Wave | 57.6 | **18.0** | 57.7 | 60.1 | **18.8** |
| same after 20 ticks | 59.1 | **18.4** | 57.6 | 60.0 | **19.7** |
| Mixed2048 fixture, no Wave | 16.7 | 16.3 | 16.1 | 18.2 | 14.7 |
| dense synthetic 1.52 M cells | 47.8 | **24.8** | 47.7 | 48.8 | **22.2** |
| dense synthetic + Wave | 90.0 | **30.7** | 90.3 | 83.3 | **25.5** |

clang 23.1 (llvm-mingw, Windows x86-64, static) is the GDExtension compiler. The
acceleration survives that production toolchain. The non-Wave Mixed2048 World, whose
stream has the fewest zero runs, is unchanged within noise (16.7 → 16.3 ms). The
quiescent projection behaves the same. The physical hash runs three times per Wave
Mixed2048 spawn (candidate facts, retained-World preparation hash, commit guard), so
the expected saving is about 3 × 40 ≈ 120 ms. That is unconfirmed until the combined
physical B-C-C-B.
