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

## Follow-up: redundant and slow construction hashing

An offline decomposition (WSL g++ `-O3`, prepared 2048² World, 1.52 M non-empty cells)
split one `capture_native_facts` into: cell gather 45 ms, SHA-256 final-cell payload
digest 122 ms, and whole-World FNV-1a `physical_state_hash` 48 ms. The portable SHA-256
ran at about 270 MB/s because it copied one byte at a time and made six tiny updates per
cell. Each preparation computed that payload digest four times. The builder's facts
capture was used only for its payload binding, and it also paid a discarded physical
hash. All three changes keep every digest byte-identical:

| Commit | Change | Identity evidence |
|---|---|---|
| `66cb175d4` | `Sha256` compresses whole blocks from caller bytes and uses x86 SHA extensions when CPUID reports them. Portable compression otherwise, and always on Web/MSVC. The payload digest stages its exact 22-byte per-cell little-endian field bytes in bounded batches. | FIPS known answers; every length 0..1100 under seven split patterns against `Sha256::portable_of`; 1.52 M-cell payload equals the per-field reference |
| `a4b728fc3` | `receipt::capture_native_payload` (same preconditions, gather and digest) replaces the builder's full facts capture. `capture_native_facts` uses it. | Same function computes the facts payload |
| `8d1a34369` | Without `water-normalize-v1` the setup reuses its already-computed payload digest for the unchanged final cells. | Cells are moved, not modified |

Offline: payload digest 122 → 28–31 ms; raw SHA-256 130 → 19–25 ms on 34.9 MB;
builder 666 → 276 ms. Native `make build/tests` passed 192 (Linux g++) after each change.

The physical repeats use the same machine, witness and local-build method as above. Each
pair's B is the preceding head with its own local DLL: `85d9a5d5c` (`0eb19ae8…`), then
`66cb175d4` (`d0404283…`). The final C is `8d1a34369` (`0f818f99…`). All 32 processes
passed with complete recorders.

| Mixed2048, median of 6 cases (ms) | P1 | S1 | S2 | P2 | → | Q1 | T1 | T2 | Q2 |
|---|---:|---:|---:|---:|---|---:|---:|---:|---:|
| Change under test | before SHA | SHA | SHA | before SHA | | before payload/setup | payload/setup | payload/setup | before payload/setup |
| Native prepare total | 433 | 350 | 355 | 433 | | 381 | 329 | 335 | 381 |
| · builder (setup) | 220 (59) | 156 (8) | 158 | 219 | | 167 (10) | 112 (5) | 118 | 168 |
| · builder capture | 104 | 87 | 87 | 105 | | 90 | 30 | — | — |
| Owner admission, recording on | 743 | 682 | 696 | 757 | | 746 | 706 | 720 | 716 |
| Owner admission, recording off | 839 | 670 | 675 | 777 | | 705 | 628 | 653 | 702 |
| Draw-gap p95, on | 18.2 | 18.2 | 18.4 | 18.3 | | 19.0 | 19.3 | 19.4 | 18.9 |

Wave512 native preparation fell 70 → 49 ms (SHA) and 50 → 40–44 ms (payload/setup).

In the second pair, the scene-replacement case's synchronous Main request was 295/305 ms
in T1/T2 against 234/251 ms in Q1/Q2 with recording on (off: 256/244 against 237/244).
All of the difference is in `workbench_request_assembly`, the pure-GDScript
`Setup.rectangles` compile (the stall the separate Restore memo removes). It makes no
native call, and Q and T run identical GDScript. It is recorded as unexplained Main-side
variance, not attributed to these changes.

Focused Godot suites on the final DLL, all with 0 failures:
`test_liquid_prepared_host` (72), `test_liquid_level_preparation` (493),
`test_liquid_physical_preparation` (32), `test_liquid_physical_transaction` (93),
`test_explore001_generated_workbench` (77; Godot and native generated-grid SHA-256
agree), `test_workbench_material_baseline` (102), `test_liquid_default_demo_preparation`
(167) and `test_liquid_sampled_preparation` (71).

A faster non-cryptographic hash (for example MurmurHash3) was considered and rejected
for these fingerprints. They are integrity checks, installed-World identity, policy
admission and receipt evidence shared with Godot, Python tools and retained reference
vectors. Replacing them would be a versioned identity transition, and collision
resistance matters for authored inputs. After these changes SHA-256 costs about 10–20 ms
per Mixed2048 preparation, so the remaining gain would be small.

## Follow-up: cell read-back and terrain copy

| Commit | Change | Identity evidence |
|---|---|---|
| `8eaec7c55` | Prepared collider tiles come from `World::copy_hard_surface_bits`, not a dithered copy of every material byte. `hard_surface::chunk_rectangles` finds runs with bit scans and merges x-ordered lists instead of two hash maps per tile row. The live projection path uses the same core. | The existing test checks stored bits equal the display projection. A new test checks rectangles against a verbatim copy of the original builder on nine patterns. |
| `7ec799934` | `World::copy_stored_cells` copies exact stored lanes with one chunk lookup per run. `capture_native_payload` counts and then streams canonical cells through a shared `PayloadHashWriter`, without a whole-World tuple list. | A new test checks every lane against per-cell `stored_*` reads. The 1.52 M-cell payload equals the per-field reference. |
| `3c372ba50` | Reviewed transition for protected `native/src/world.cpp` (`9cdc78a8…` → `bb3a7c70…`). | `docs/audits/2026-11-29-world-copy-stored-cells-transition.md`; `compatibility.py` PASS, 41 compatibility tests OK |
| `db31294df` | `prepared_liquid_world_values` reuses the candidate `physical_state_hash` already captured in its receipt facts, instead of rehashing the unchanged private World. Continuations still compute it. | The existing transaction test requires receipt hash = publication hash. The level-preparation test checks it against the committed World. |

Offline (2048²): the payload capture fell from 66–72 to 45–50 ms. The stored-bits terrain
input takes 3–5 ms (a display projection plus bits took 12 ms), and rectangle building
takes 0.3 ms. Native tests passed 194.

| Mixed2048, median of 6 cases (ms) | R1 | U1 | U2 | R2 | → | V1 | W1 | W2 | V2 |
|---|---:|---:|---:|---:|---|---:|---:|---:|---:|
| Change under test | before read-back/terrain | read-back/terrain | read-back/terrain | before read-back/terrain | | before hash reuse | hash reuse | hash reuse | before hash reuse |
| Candidate facts capture | 92 | 80 | 81 | 96 | | — | — | — | — |
| Terrain step (`prepared_liquid_world_values`) | 78 | 64 | 65 | 75 | | 63 | 3.6 | 4.4 | 63 |
| Preparation → terrain packet | 438 | 414 | 418 | 444 | | 436 | 368 | 348 | 424 |
| Owner admission, recording on | 680 | 649 | 638 | 661 | | 659 | 597 | 571 | 625 |
| Owner admission, recording off | 707 | 650 | 661 | 660 | | 649 | 587 | 573 | 630 |
| Draw-gap p95, on | 19.2 | 19.7 | 19.8 | 19.7 | | 20.6 | 19.2 | 19.0 | 18.6 |

B arms used `8d0c53bc2` (local DLL `0f818f99…`) and then `3c372ba50` (`cbf293c0…`); the
final C is `db31294df` (`60a225b5…`). All 32 processes passed with complete recorders.
Focused Godot suites on the final DLL passed with 0 failures:

- `test_liquid_physical_transaction` (93)
- `test_liquid_physical_preparation` (32)
- `test_liquid_level_preparation` (493)
- `test_liquid_prepared_host` (72)
- `test_liquid_sampled_preparation` (71)
- `test_liquid_trial_body` (117)
- `test_liquid_reference_body_poses` (50)
- `test_liquid_default_demo_preparation` (167)

`test_explore001_generated_workbench` (77), `test_workbench_material_baseline` (102) and
`test_workbench_canvas` (140) also passed on `3c372ba50`.

The scene-replacement Main request (the GDScript `Setup.rectangles` compile) varied
between 243 and 359 ms across these arms in both directions. The separate Restore memo
removes it.

## Residuals and unresolved findings

- Across all changes, Mixed2048 owner admission is now about 0.57–0.60 s per spawn
  (from 0.93–1.05 s), against the 250 ms maximum objective. Remaining native admission is
  about 300 ms:
  - candidate facts capture ~80 ms, mostly its `physical_state_hash`
  - retained-World `physical_state_hash` ~58 ms
  - cell install ~50–56 ms
  - builder payload capture ~30 ms
  - input and owner sample ~45 ms

  `physical_state_hash` is a byte-serial FNV-1a in protected `world_pressure.inc`. Its
  value is identity, so it cannot be accelerated without an identity transition. It still
  runs three times per spawn: candidate capture, retained guard and commit guard.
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
