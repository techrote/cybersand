# WB800-06B: MSVC qualification integration, runtime-file SHA-256 and release attribution

Dated record, 30 November 2026, Draft PR #800. It follows
[WB800-06A](2026-11-30-world-physical-hash-zero-run-transition.md) and implements
shortlist item 2 of [WB800-05](2026-11-29-wb800-05-fingerprint-admission-research.md),
plus measurement-only release laps. No protected World source changes, and no
runtime is published. The local DLL is not CI custody. The physical B-C-C-B is
WB800-06C.

## 1. Hosted MSVC qualification integration (`8dee4e041`)

**Cause.** The PressureFlow source-built Windows workflow (run `46332843320`) failed
with LNK2019/LNK1120. `test_world.cpp` registers `test_physical_hash_oracle()`, but
`native/tests/test_physical_hash_oracle.cpp` was absent from that workflow's explicit
`cl` source list.

**Entry points that enumerate the complete native suite.** The Makefile's
`TEST_SOURCES` already had the unit (06A). `tools/ci/verify_native_shards.py` derives
cases from the registry at run time, so nothing else needed changing.

| Entry point | Change |
|---|---|
| `.github/workflows/pf-gas-exact-windows-native.yml` (hosted qualification) | Adds the unit and `/DCYBERSAND_PHYSICAL_HASH_ORACLE`; the path filter adds the new test and `fnv_zero_run.hpp` |
| `build_windows_msvc.bat` (developer) | Adds the unit and the previously missing `test_workbench_pressure_heads.cpp`; oracle on for the test binary only; benchmark and DLL unchanged |
| `tools/ci/pf522_msvc_build_bccb.cmd` (historical baseline/candidate) | Adds the unit only where the checked-out revision contains it; no oracle define, so both comparative arms keep identical execution |

**Local reproduction.** MSVC Build Tools 2022 ran the workflow's exact `cl` line over
`git archive HEAD`. It compiled and linked; the run reported **197 tests passed**,
with 40,019 production hashes compared with the oracle and 0 differences. The new
code adds no MSVC warnings; the C4333 and C4127 reports come from the pre-existing
per-byte helpers and the persistence writer. A dry run of the PF522 script, with `cl`
replaced by `echo` and a baseline tree lacking the unit, compiles the baseline without
it, the candidate with it, and neither with the define (`PF522_MSVC_SOURCE_BUILDS_PASS
original`).

Production builds never define the oracle: the GDExtension, `build/benchmark`, shared
libraries and the throughput benchmarks. The precise list of oracle-enabled targets is
now in the 06A record, corrected from an earlier "every native test build" summary.

## 2. Fresh runtime-file SHA-256 (`fbbff0f2c`)

`CyberDemoBridge::loaded_native_runtime_values()` keeps its schema-1 keys, statuses,
details and qualifications:
- `observation_source` is `godot_library_path_current_file_v1`.
- `mapped_module_binding` stays `unverified`.
- Publication matching remains separate, in `liquid_host_evidence.gd`.

The path still comes from Godot's `get_library_path`. Only the digest computation
changes. `FileAccess::get_sha256` is replaced by `observe_file_sha256(path,
1 MiB, false)`, which works as follows:
- **Fresh read.** It opens one `FileAccess` handle on every call (no cache) and reads
  exactly the length seen at open, in bounded `get_buffer` chunks, into
  `cybersand::Sha256`. That uses the SHA extensions when CPUID reports them, otherwise
  the portable compression; `use_portable_compression()` forces portable for
  qualification.
- **One stream.** The reported size is the number of bytes hashed, so size and digest
  come from the same stream.
- **Refusals.** A short chunk is `incomplete_read`. A trailing byte after the opened
  length, or a different length afterwards, is `inconsistent_length`. Either is refused
  without a digest. So are `unavailable`, `open_failed` and `invalid_request`.
- **Runtime observation.** It reports `path_file_observed` only on `observed`.
  Otherwise it keeps the existing unavailable detail.

**Regression.** `test_native_runtime_file_observation` passes 215 assertions, 0
failures. It checks:
- **Actual runtime library.** Schema keys are unchanged. The digest equals both
  `FileAccess.get_sha256` and `HashingContext` over the file bytes, the size equals
  the file length, and the digest is lowercase hex. Direct observations with 64 KiB +
  7, 4 KiB and 1 MiB chunks match under both compressions, and a repeated observation
  is stable.
- **Fixtures.** Files of 0, 1, 55, 56, 63, 64, 65, 127, 128, 4095–4097,
  65535–65537, 1 MiB ± 1 and 3 MiB + 7 bytes, with chunks of 1, 7, 64, 4096 and 1 MiB
  under both compressions, all equal Godot. The empty file equals the SHA-256 of no
  bytes.
- **Freshness.** An in-place byte change is observed freshly.
- **Refusals.** Empty path, missing file, directory and invalid chunk sizes return no
  digest or size.
- **Not testable here.** Incomplete reads and growth during a read cannot be produced
  deterministically from a single-threaded script; those refusal paths are
  source-reviewed only.

Existing evidence suites pass on the new DLL: `test_liquid_host_evidence` (58),
`test_workbench_authoring_patch` (131) and `test_workbench_host_claim_native` (109).

**Throughput** (headless Godot 4.7, the 6,964,224-byte runtime DLL, median of 9,
Ryzen 5 5600X with SHA extensions):

| Observation | µs |
|---|---:|
| Previous: `FileAccess.get_sha256(path)` | 21,250 |
| New: `loaded_native_runtime_values()` (whole observation) | **5,475** |
| New stream, portable compression forced | 23,255 |

The host evidence observation runs on both admission turns. The expected saving is
therefore about 2 × 15.8 ≈ 32 ms per spawn on every scene, unmeasured until WB800-06C.
CPUs without SHA extensions keep the same digest at about the previous cost.

## 3. Retired-World release attribution (`9d2f5fd19`)

`commit_liquid_world` still releases the retired candidate at the same point,
synchronously, on the worker thread. The implicit destructor's member order (reverse
declaration) is preserved explicitly:
1. Candidate storage: receipt, setup, continuation values and bodies.
2. Render exchange.
3. World, with its worker pool.
4. Workbench sample.

The three owners are moved into locals only so each release can be timed. Four
diagnostic values, `retired_release_{candidate_storage,render_exchange,world,workbench}_duration_usec`,
are recorded with `PhaseClock::put`, nested inside `retired_release_duration_usec`.
The worker imports them as `native_commit_*`. `test_prepared_admission_diagnostics`
(190 assertions, 0 failures) requires them present, non-negative and summing to no
more than the release interval.

Headless (non-Workbench microscenario and desktop) samples, in µs:

| Commit | Total | Storage | Exchange | World | Workbench |
|---|---:|---:|---:|---:|---:|
| Worker loop, serial 11 / 14 / 16 / 17 | 2987 / 3498 / 3190 / 3002 | 1–2 | 228–263 | 2736–3256 | 0 |
| Desktop water / ordinary | 2098–2546 / 2318 | 2–10 | 212–311 | 1881–2281 / 2004 | 0 |

The World dominates in these small scenes. The Mixed2048 Workbench split (16–25 ms in
total) will be measured physically in WB800-06C. No deferred destruction or new
ownership is introduced.

## 4. Closure checks

All checks ran at source `9d2f5fd19`.

| Check | Result |
|---|---|
| Native `build/tests`, WSL g++ 13.3 | 197 tests passed; 40,019 production hashes compared with the oracle, 0 differences |
| Native `build/tests_sanitized` (ASan/UBSan, `halt_on_error=1`) | 197 tests passed; same counts |
| 32-bit i686 Windows (llvm-mingw clang 23.1, oracle on) | 197 tests passed; same counts; SHA dual-path parity on `x86_sha_extensions` |
| MSVC, the workflow's exact line | 197 tests passed; same counts |
| Godot, 18 WB800-06A suites on the 06B DLL | All 0 failures, including the pinned LCB pressure goldens, CYPS hash continuation, the transaction, admission diagnostics and host suites |
| Godot, 06B focused suites | 0 failures: runtime file observation 215, host evidence 58, authoring patch 131, host claims 109 |
| `tools/material_catalogue/compatibility.py` | PASS; no protected source changed in 06B |
| `tools/ci/check_docs.py`, `check_m11_consistency.py`, `git diff --check` | Pass |

The frozen physical-hash vectors still hold: the native Wave, pressure and LCB tests
and the Godot goldens all pass unchanged.

The local DLL is SHA-256 `8144e925be9f79e3730ddbd61bc05cc18d0b6cf0ed15624f4674e35a212733fe`.
It was built from the same native and extension sources with llvm-mingw clang 23.1
and a local godot-cpp, so it is not CI custody. `check_repository.py` still reports
the committed runtimes stale for the native inputs. That is the expected publication
gate, which is left to integration.
