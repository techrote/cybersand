# Ordinary Workbench performance: native admission, terrain install and commit-turn phases

Dated engineering evidence, 29 November 2026. It times every stage of the physical
halt that each Mixed2048 Place/Reset/Restore causes. It records two narrow changes
and their matched physical B-C-C-B repeat, plus one unresolved finding. It grants no
mainline promotion, physical owner acceptance or default change beyond the committed
code. The companion Restore authored-run memo record
(`docs/audits/2026-11-29-workbench-restore-authored-runs.md` on branch `perf/workbench-restore-authored-runs-cache`) owns the Restore-only Main stall; it is not on this branch, so every
arm here keeps its 215–240 ms Restore request.

## Identities

| Item | Identity |
|---|---|
| Starting source | `ac17b84c269614e161a387eca255b3d8d199de12` |
| B (instrumented, no change) | `0f025082be3482c384c132e15be3f05ae32489f5` (`4cd17d2b8` worker marks + `0f025082b` commit-turn/native timers) |
| C (both changes) | `85d9a5d5ccb93c738cda9b3711b1d1d332236ad3` (`e355c8d47` lazy retained capture, `85d9a5d5c` terrain budget) |
| Engine | official Godot 4.7 stable `C:/Godot_v4.7-stable_win64.exe`, SHA-256 `b2ca888d…` |
| CI native (phase 1 only) | `0fa95cd8b995…` from run 46132881112 artifact `pubpres-mainline-runtimes-windows-46132881112-1` |
| Local B native | `6f35318d3eae6989ff7dcc6ca2f0bd4d3d85cd3e8b6042a9135bd146a2632247` |
| Local C native | `0eb19ae8041dbbc2c03765ba4191b5783c8f2f4a26716728c1727b21706c781c` |
| Machine | Windows 11, Ryzen 5 5600X, TITAN RTX via ANGLE D3D11; Stock Safe, Full two-slot, `physical_owner`, all-worker completion |
| Witness | committed `tools/pubpres_mainline/run_spawn.py --scene mixed2048 --scene wave512 --recording both` |

**Local native custody gap.** No Windows compiler exists on the Windows host. B and C were
compiled in WSL Ubuntu 24.04 with llvm-mingw clang 23.1.0 (the CI compiler version)
and the CI compile line (`-O3 -DNDEBUG`, same source list and prefix maps). The local
pinned godot-cpp library is `04864a7d…`, not the CI `5310c2ed…`, so these DLLs are not
CI custody. The committed reader refuses a non-CI build, so a scratch wrapper replaced
only `common.install_runtime`/`observed_runtime`. It declares the local build in the
staged manifest and checks loaded native and Rapier bytes. Witness, fixtures, staging,
import and every pass check were the committed ones. B and C used the same toolchain, so
the comparison is matched. Local B tracks the CI DLL on the same source: Mixed2048
preparation-to-packet median was 638 ms versus 662 ms. A source-matched CI runtime
publication is still required before merge (see Gaps).

## Instrumentation (diagnostic only)

- The worker and host record absolute `Time.get_ticks_usec()` marks at request, latch,
  apply, host validation, native prepare start/end, host evidence observation, sampled
  owner and pending-values copy. The marks travel in the Main-bound publication as
  `worker_admission_usec` and appear only in the existing `terrain_packet` spawn row.
- The commit turn records Main ready, worker pickup, host re-validation/re-observation,
  native commit start/end, apply end and first snapshot publication. These marks appear
  in the `physical_adopted` row.
- `CyberDemoBridge.get_last_liquid_preparation_timing()` returns steady-clock phase
  durations of the latest prepared candidate. `PreparedWorldBuilder::prepare` fills an
  optional `PreparationTiming*`.
- No value is a receipt, hash, refusal, readiness or identity input. Rows are bounded
  integer scalars (at most 48 keys).

## Where the Mixed2048 halt goes (B, physical, recording on, median of 6 cases)

| Stage | Mixed2048 (ms) | Wave512 (ms) |
|---|---:|---:|
| Main preparation end → worker latch | 2–20 | 9–12 |
| Native `prepare_liquid_world` total | **529** | 84 |
| · eager retained-World `capture_native_facts` | **104.5** | 15.1 |
| · builder (normalize 47, cell install 48, builder capture 104, ledger 9) | 213 | 38 |
| · candidate `capture_native_facts` | 105 | 16 |
| · retained-World `physical_state_hash` (commit guard input) | 57 | 7 |
| · input map/tuples, owner sample, receipt, other | ~50 | ~8 |
| Host evidence observation | 23–29 | 23–25 |
| `prepared_liquid_world_values` (terrain copy) | 69 | 8 |
| Terrain collider install (Main) | **100–108** over 7–8 frames, ~5 ms of work | 16 over 2 frames |
| Ready → adoption (commit turn) | 123 | 54 |
| · host re-validation and evidence re-observation | 23 | 24 |
| · native `commit_liquid_world` | 73 (old-World hash guard 57) | 10.5 |
| · first snapshot publication, Main pickup | ~25 | ~17 |

GDScript contract validation, option assembly and the sampled owner each cost under
1 ms. Three whole-World fact captures (~312 ms) dominate native admission. The
retained-World capture is used only by construction refusals.

## Changes

1. **Lazy retained capture** (`godot/native_extension/cyber_prepared_liquid_world.hpp`).
   The retained World is only read before commit. Its facts are therefore identical
   at every refusal point, so the capture now runs inside `record_refusal`, beside the
   existing "after" capture. The cheap preconditions (setup descriptor and completed
   boundary) are still checked first, so acceptance is unchanged.
2. **Prepared Workbench terrain budget** (`godot/scripts/main.gd`). Previously the frozen
   provisional Workbench owner used 32 chunks / 750 µs per frame. It now uses the
   existing lock-step Workbench budget of 128 chunks / 4 ms, which the code already
   documents for this "Rapier cannot step until terrain installs" case. Other prepared
   owners keep the general budget. `MIN_FROZEN_PHYSICS_FRAMES` (2) is unchanged.

Native World and worker ownership, Water behaviour, the two-slot history, Stock Safe,
the physical-owner actors, RAMCACHE, Strata and ObjectShard M4 are untouched.

## Matched physical repeat (B-C-C-B, same machine, same fixture and controls)

Recording on/off ran as separate processes. Both scenes ran all six production cases.
All 16 processes passed the witness. Every recording-on process had a complete recorder,
and every process CPU sampler was complete. Values are medians over six cases (range).

| Mixed2048, recording on | B2 | C1 | C2 | B3 |
|---|---:|---:|---:|---:|
| Native retained capture | 104.5 | 0.0 | 0.0 | 108.7 |
| Native prepare total | 528.8 | 453.9 | 454.4 | 556.5 |
| Preparation → terrain packet | 652.0 | 578.1 | 581.4 | 673.3 |
| Terrain install (frames) | 108.1 (7.5) | 16.7 (2) | 15.6 (2) | 100.6 (7) |
| Terrain step per-frame maximum (µs) | 1272 | 4025 | 4073 | 974 |
| Ready → adoption | 123.3 | 125.5 | 134.8 | 132.8 |
| Owner admission = first coherent draw | 924.6 | 799.8 | 780.8 | 952.9 |
| Physical gap maximum (case median) | 933.2 | 808.0 | 813.2 | 968.4 |
| Draw-gap p95 / case maximum (median) | 19.6 / 67.9 | 19.0 / 72.9 | 19.3 / 76.1 | 19.5 / 72.7 |

| Mixed2048, recording off | B2 | C1 | C2 | B3 |
|---|---:|---:|---:|---:|
| Owner admission | 1052.1 | 798.0 | 756.0 | 970.2 |
| Draw-gap p95 / case maximum | 19.4 / 85.6 | 19.2 / 72.8 | 19.2 / 72.1 | 19.3 / 71.9 |

| Wave512, recording on | B2 | C1 | C2 | B3 |
|---|---:|---:|---:|---:|
| Native prepare total | 84.4 | 72.8 | 66.0 | 87.1 |
| Owner admission | 240.5 | 227.1 | 217.3 | 239.7 |
| Physical gap maximum | 254.5 | 242.0 | 234.2 | 260.0 |
| Draw-gap p95 / case maximum | 18.6 / 21.0 | 18.4 / 21.0 | 18.4 / 19.9 | 18.6 / 21.7 |

Net effect: the Mixed2048 halt per Place/Reset/Restore fell by about 145–170 ms (from
925–953 ms to 781–800 ms with recording on, and 970–1052 ms to 756–798 ms off).
About 105 ms came from the native capture and about 85–90 ms from terrain. Wave512 fell
about 15–25 ms; its terrain was already two frames. Draw-gap p95 was unchanged at
18–20 ms. The worst per-case draw gap (230–250 ms) is the Restore request frame in
every arm, because the memo is not on this branch. Post-admission steps/s matched
across C1/C2/B3 (45–46). B2's 55.6 was an outlier in its own direction.

Refusal receipts are byte-identical. With B and C DLLs, the SHA-256 of every
construction-attempt `canonical_bytes` matched in instrumented copies of
`test_liquid_prepared_host` (typed normalization refusal) and `test_liquid_level_preparation`
(level refusal paths).

Regressions on C (headless, 0 failures): `test_liquid_physical_transaction` (93),
`test_liquid_physical_preparation` (32), `test_liquid_prepared_host` (72),
`test_liquid_sampled_preparation` (71), `test_liquid_default_demo_preparation` (167),
`test_liquid_desktop_default_host` (86), `test_liquid_level_preparation` (493),
`test_liquid_trial_body` (117) and `test_liquid_reference_body_poses` (50). Native
`make build/tests` (Linux g++) passed 192 tests, including construction-refusal and
run-receipt suites.

## Residuals and unresolved findings

- Mixed2048 still halts physics for about 0.78–0.80 s per spawn, against the 250 ms
  maximum objective. Remaining native admission is about 454 ms. Two whole-World captures
  remain (builder ~104 ms, candidate ~105 ms), plus normalization 47 ms, cell install
  48 ms and the retained hash 57 ms. Removing a second capture means sharing facts across
  a candidate whose region, obstacles and cores change after the builder. That is not a
  narrow change and is left for a separate design.
- **Commit turn (unresolved).** Its ~123 ms is waiting on its own work, not on another
  thread: pickup takes 0.4–2 ms. The time is native commit (73 ms, of which 57 ms is the
  retained-World `physical_state_hash` that guards "World changed after preparation"),
  the host re-validating and re-collecting the evidence observation (23 ms, a repeat of
  the preparation turn's) and the first snapshot (~13 ms). The hash guard is a safety
  check, and the repeated observation is a host evidence contract. Narrowing either is
  an ownership/evidence decision, not established here.
- `prepared_liquid_world_values` copies all material cells and rebuilds terrain chunks
  (69 ms). This is unchanged.
- The CI/committed runtime predates these native changes. `check_repository.py` and the
  Godot/provenance gates need a source-matched runtime publication before any merge.
- The witness records draw callbacks, not scanout, and these are bounded witnesses, not
  five-minute owner acceptance.
