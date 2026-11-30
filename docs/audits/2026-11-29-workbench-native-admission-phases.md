# Ordinary Workbench performance: native admission, terrain install and commit-turn phases

Dated engineering evidence, 29 November 2026. It times every stage of the physical
halt that each Mixed2048 Place/Reset/Restore causes. It records two narrow changes
and their matched physical B-C-C-B repeat, plus one unresolved finding. It grants no
mainline promotion, physical owner acceptance or default change beyond the committed
code. The companion Restore authored-run memo record
(`docs/audits/2026-11-29-workbench-restore-authored-runs.md` on branch `perf/workbench-restore-authored-runs-cache`) owns the Restore-only Main stall; it is not on this branch, so every
arm here keeps its 215–240 ms Restore request.

## Current status (30 November 2026, after WB800-06C)

The rest of this record is dated history. These were the owner-observed Mixed2048
Place/Reset/Restore admissions on the physical machine, by stage:

| Stage | Mixed2048 admission | Source |
|---|---|---|
| Start of PR #800 (historical) | 0.93–1.05 s | this record, phase 1 |
| After lazy capture and terrain budget (historical) | 0.76–0.80 s | this record |
| After SHA-NI and hash reuse (historical) | 0.63–0.72 s | follow-up section |
| After bulk read-back and collider bit scans (historical) | 0.57–0.60 s | follow-up section |
| After the Restore memo (WB800-04, historical) | 0.53–0.67 s | WB800-04 section |
| WB800-05 head `68f08f808`, re-measured as B in WB800-06C | median 0.55–0.56 s (0.51–0.67) | [WB800-06C](2026-11-30-wb800-06c-physical-qualification.md) |
| **Current: WB800-06B head `87fe0b7aa`, measured as C** | **median 0.41–0.42 s (0.34–0.52)**; worst frame ≈ 39 ms | [WB800-06C](2026-11-30-wb800-06c-physical-qualification.md) |

Wave512 is now 0.14–0.16 s (median), from 0.19–0.20 s. The 250 ms objective is still
unmet for Mixed2048. The residual ranking and the delivery recommendation are in the
WB800-06C record. All measurements use local llvm-mingw DLLs, not CI custody.

*Correction (WB800-06B):* the statement below that no Windows compiler exists on the
host is outdated. MSVC Build Tools 2022 is installed and reproduced the hosted MSVC
native qualification. The GDExtension DLLs are still built with llvm-mingw clang, the
CI compiler.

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

## Instrumentation integrity and qualification (WB800-R03/R04)

### SHA-256 compression qualification (R03)

- The native suite prints the compression `Sha256::of` actually executes. On the owner
  Ryzen 5 5600X (`sha_ni` present) it reports `x86_sha_extensions (dual-path parity)`.
  `portable_of` always runs the portable compression, so these comparisons are real
  accelerated-vs-portable parity on capable hardware. On a CPU without SHA extensions
  the same test qualifies only the portable fallback and says so.
- Native parity evidence:
  - FIPS known answers
  - every length 0..1100 under seven split patterns
  - empty and null spans at buffer phases 0/1/37/63/64/65
  - one 9 MiB message
  - 64 random messages up to 200 kB with random split updates

  Linux g++ (194 tests), AddressSanitizer/UBSan, and 32-bit i686 Windows (below) all
  passed.
- Shipped-DLL parity: `CyberDemoBridge.get_sha256_compression()` and
  `CyberDemoBridge.sha256_hex(bytes, portable)` expose the executed compression. The new
  `test_native_sha256_paths` (75 assertions) reports `compression=x86_sha_extensions
  qualification=accelerated_and_portable`. Both native paths match Godot's independent
  `HashingContext` SHA-256 on 37 lengths up to 4 MiB + 13.
- Each preparation's diagnostics also carry `native_sha256_x86_extensions_flag`.
- Gap: no CPU without SHA extensions was exercised. Fallback parity there rests on
  `portable_of` running on this machine.

### 32-bit dimension validation (R03)

The existing llvm-mingw toolchain (clang 23.1.0) has an `i686-w64-mingw32` target. The
complete native suite (`TEST_SOURCES` plus core sources, `-O1 -static`) was built as a
PE32 i386 executable and run on Windows 11 under WoW64: 194 tests passed, including the
stored-cell refusals for widths of 2^32 and `INT64_MAX/2`, which exceed the 32-bit
`size_t`. Rebuilding the same tests against the pre-fix `world.cpp` (`3c372ba50`) made
the stored-cell test terminate with `0xC0000094` (STATUS_INTEGER_DIVIDE_BY_ZERO). That
reproduces WB800-R01, which the correction fixes. No WebAssembly toolchain is installed
locally, so WASM itself remains a qualification gap. The 32-bit run covers the same
`size_t` width.

### Diagnostic accuracy (R04)

- **Typed fields.** Every diagnostic now declares its kind:
  - `*_at_usec`: absolute `Time.get_ticks_usec()`
  - `*_duration_usec`: elapsed
  - `*_count`, `*_flag` (0/1) and `*_id`

  The former `native_input_cells_usec` was a cell count with a duration suffix. It is
  now `native_input_cell_count`. The former `native_retained_capture_usec`, after the
  lazy capture, measured only preconditions and is now
  `native_retained_preconditions_duration_usec`. The publication key is
  `worker_admission_diagnostics`. Main keeps at most 48 integer fields with a declared
  suffix. Earlier tables in this record use the pre-rename names (worker/host `*_usec`
  were absolute; `native_*_usec` were durations).
- **Stale host marks (fixed).** The tower and water installs never set `_admission_host`.
  A physical candidate they staged could therefore merge marks from a different host's
  earlier install into its publication and its commit-turn row. Every install site now
  sets it, and every latch clears it.
- **Commit association (fixed).** Commit-turn observations carry `preparation_token_id`
  and `committed_flag`. A refused commit retires its marks instead of publishing them on
  the next snapshot. Main attaches commit marks only when the token equals its own
  prepared identity's token. The adopted path could not previously attach another
  transaction's marks, because adoption follows its own commit snapshot, but it relied
  on that ordering. The association is now explicit.
- **Race (fixed).** `main_ready_at_usec` is now read under the worker mutex together
  with readiness.
- **No influence on decisions.** Diagnostics ride beside the publication identity.
  `complete_prepared_physical_liquid` compares only token, serial, epoch, instance and
  body digest. The receipt never contains them. Native timing is never a refusal or
  receipt input.

  `test_liquid_physical_transaction` (119 assertions) checks, on every refused,
  superseded, reset and accepted serial:
  - diagnostics carry their own token
  - they are typed and bounded
  - absolute marks are complete and non-decreasing
  - native durations fit inside their host window
  - readiness accepts an identity with diagnostics stripped
  - commit observations start bound to the committed token
  - the applied receipt has no diagnostic keys
  - Main copies nothing without an observer, rejects another token's commit marks and
    drops untyped, non-integer or excess fields
- **Phase attribution (corrected).** The original "`prepared_liquid_world_values`
  (terrain copy) 69 ms" was mostly the candidate's whole-World `physical_state_hash`
  (~57 ms). Reusing the receipt's value reduced that step to 3.6–4.4 ms. The commit
  turn's "57 ms hash guard" is inferred from the identical retained-hash duration in
  preparation; it is not separately timed inside `commit_liquid_world`.
- **Cost.** In a headless Godot measurement over 20,000 rounds × 3, collecting a full
  30-field admission set on the worker and host costs about 20 µs per spawn, whether or
  not recording is enabled. With recording off (no observer), Main's observation calls
  cost 0.5 µs; with it on, about 29 µs. Ordinary snapshot publication pays one boolean
  test (~12 ns) instead of the former two dictionary lookups. The native `PhaseClock`
  (about 15 steady-clock reads and 18 Dictionary writes per preparation) was not timed
  separately; it is the same order as the GDScript figure. All are below 0.01% of a
  ~580 ms spawn.

## Definitive boundary and diagnostic closure (WB800-03B)

### Native corrections

`6ed7bad04` derives each hard-surface bit's word and bit in 64-bit arithmetic before
narrowing (`bit_rows::position`); the reviewed transition is commit `f64d61643`, recorded in
the [hard-surface transition record](2026-11-29-world-hard-surface-bits-transition.md).
On 32-bit i686 Windows the regression reports the original narrowed arithmetic wrong for
all 7 offsets at or beyond 2^32; Linux g++ (196), AddressSanitizer/UBSan and 32-bit
Windows (196) pass. A bounded inspection of both copy functions found no other
narrowing, overflow or indexing defect.

### Real worker-loop qualification

`test_prepared_admission_diagnostics` (182–183 assertions; the count varies only with
how many frozen frames readiness takes) passed twice on the rebuilt DLL.

**Worker-thread part.** Runs the actual worker thread (`start_worker`). Before the first
latch it seeds a stale decoy host whose marks are 7 µs. It then drives these
transactions: accepted (recording on), Main-refused, superseded, accepted (recording
off), commit-refused (see correction below), accepted twice more, and stopped
while pending. It checks:
- Each publication's diagnostics carry its own token and only its own install's host
  marks; the decoy never appears.
- Request, latch, apply, install and publication marks are ordered in the real loop.
- Readiness accepts the identity with diagnostics stripped.
- Accepted commits publish observations bound to their own token: `committed_flag=1`,
  ordered ready, re-observation, commit, apply-finished, snapshot-started and
  snapshot-published marks, and direct native commit phases inside both their total and
  the worker window.
- Refused, superseded and stopped transactions publish nothing; the published marks
  still name the last real commit.
- With recording on, Main rows carry exactly that token's bounded observations. With
  recording off, Main copies nothing.
- Committed Worlds equal their prepared candidates, and receipts carry no diagnostic
  fields.
- Observation state stays bounded across repeated admissions.

**Desktop part.** Alternates real Main/worker water reference-body, tower, water,
ordinary articulated and water admissions (recording disabled), each with a fresh
token, matching commit observations and a diagnostics-free receipt equal to the
prepared candidate.

**Physical witness.** Workbench admissions were checked in a bounded physical witness:
local DLL `837ae89a…`, source `097e3897b`, Mixed2048 and Wave512, recording on and off;
all four processes passed. In every one of the 12 recorded cases, the `terrain_packet`
and `physical_adopted` rows carry the same `preparation_token_id`, `committed_flag=1`,
disjoint native laps, nested builder parts within their lap and native commit phases
within their worker window. Each row has at most 33 fields.

**Remaining gap.** The actual persistent resident-host path (`MicroHost.new()` for a
persistent operation) is not driven. Its effect, a different host object left in
`_admission_host`, is covered by the decoy, and the persistent path cannot stage a
physical candidate.

### Measurement integrity

- **Disjoint laps (corrected).** `PhaseClock` laps are now disjoint and exclude their
  own Dictionary bookkeeping. Previously each lap's write was charged to the next phase
  and construction setup to the first. The bookkeeping is reported in situ as
  `instrumentation_overhead_duration_nsec`.
- **Measured overhead.** Physical medians: 45.6 µs per Mixed2048 preparation and 28 µs
  per commit; Wave512 28 µs and 19 µs.
- **Nesting.** `builder_*` sub-phases are nested within `builder_duration_usec`.
  `total_duration_usec` is defined precisely in the correction below. The regression and witness
  both confirm the sums.
- **Commit turn timed directly.** A commit-side clock surrounds the unchanged guards.
  The host now marks `host_observation_started_at_usec` immediately before evidence
  re-observation.

| Mixed2048 commit turn, median (ms) | Recorded |
|---|---:|
| Native commit total | 80.1 |
| · retained-World guard (dominated by `physical_state_hash`) | 61.4 |
| · retired candidate/old World release | 19.8 |
| · swap | 0.1 |
| Host evidence re-observation | 33.5 |

  The 20 ms release of the replaced World is a newly attributed, previously hidden
  commit cost. Wave512 shows guard 7.5 ms, release 3.4 ms and re-observation 27.4 ms.
  No commit-turn optimization or guard change was made.
- **Baseline for the next performance investigation.** At `097e3897b` (local DLL):
  - Mixed2048 owner admission is 598 ms with recording on and 595 ms off.
  - Native preparation is 315 ms: candidate capture 88 ms and retained hash 63 ms.
  - Wave512 admission is 207 ms with recording on and 193 ms off.

### Evidence corrections (WB800-04)

**Injected commit refusal.** The "commit-refused" transaction in
`test_prepared_admission_diagnostics` uses a test subclass. It overrides the worker's
commit callback (`_commit_controlled_liquid_candidate`) and returns `false` before that
callback runs: no `commit_liquid_world` call, no retained-World guard, no native swap. It
qualifies the worker and host refusal lifecycle: the pending candidate is discarded and
retired, `_commit_publication_pending` stays false, no commit observation is published,
and the next accepted commit publishes only its own token. It is not evidence that the
native commit guard itself executes or refuses. That guard's refusal is exercised
directly by `test_liquid_default_demo_preparation` ("intervening edit rejects stale token
and retains edited authority") and its replay and older-token refusals by
`test_liquid_level_preparation`.

**`PhaseClock` interval.** `started` is read after the constructor's own bookkeeping
(clearing the output and writing the SHA-256 flag). `total_duration_usec` runs from that
read to the destructor's first clock read. It therefore includes every lap, every lap's
and `put()`'s Dictionary bookkeeping, and any unlapped tail. It excludes the
constructor's bookkeeping and the destructor's two final writes.
`instrumentation_overhead_duration_nsec` covers the constructor bookkeeping plus all lap
and `put()` bookkeeping, so part of it lies inside the total and part before it. The
destructor's final writes are not measured. Laps are disjoint, so the sum of laps is at
most the total; nested `builder_*` parts fit inside the builder lap.

## Restore authored-run memo convergence (WB800-04)

**Source.** The separate optimization lived only on local branch
`perf/workbench-restore-authored-runs-cache` (`3f86559c0`, `bb555b479`, evidence
`2cd968671`, based on `ac17b84c2`). It was cherry-picked unchanged onto this branch as
`f870626a8`, `d2ab0dc56` and `dca5189e3`. Its record,
[Restore authored-run memo](2026-11-29-workbench-restore-authored-runs.md), now travels
with this PR. The only conflict was the parallel status paragraph in
`pubpres-mainline-convergence.md`; both paragraphs are kept. It is a one-entry,
Main-thread-only memo inside the existing `Setup.rectangles` entry point, so no new
cache architecture is introduced. `47989a393` adds a diagnostic
`authored_runs_memo_hit_flag` to the existing `workbench_request_assembly` row, plus the
regressions below.

**Invalidation and admission.** `compile_rectangles` reads only `extent` and `edits`, so
the memo key, exact extent plus a private deep copy of the stamps under strict equality,
is complete:
- Material, liquid-policy, normalization, rule-radius, response and actor changes cannot
  alter the runs; a hit for them is exact.
- Authored edits, in place or appended, any stamp value, the extent, scene replacement
  and a 512 persistent-area start all miss and recompile.
- Failed compilations are never memoized. Callers receive copies. The paint-planner
  thread and the paint capacity probe compile without touching the memo.
- Reset and Place with retained cells do not compile runs.
- Restore of an unchanged start hits. Restore after an authored edit misses.
- Persistent-area installs without a capsule use the same keyed entry point.

The memo regression, `test_workbench_rectangles_memo` (19 checks), covers every one of
these, plus a single bounded entry across 12 distinct starts and the deep-copy
isolation. These also passed on the converged head:

| Suite | Result |
|---|---|
| `test_paint_editor_history` | 1884 checks |
| `test_workbench_actor_sandbox` | 536 checks |
| `test_workbench_actor_catalog` | 415 checks |
| `test_workbench_canvas` | 140 checks |
| `test_persistent_areas_workbench` (write mode, cache off) | 295 checks |
| `test_persistent_area_ramcache` | 591 checks |
| `test_prepared_admission_diagnostics` | 191 assertions |

**Memory and lifetime.** The memo holds one entry for the process lifetime, replaced by
each new successful Main compilation. The owner scenes retain 14 (Mixed2048) and 9
(Wave512) runs plus their stamp copy, a few kilobytes. The worst case is bounded by the
32,768-stamp and `MAX_RUNS` limits. Peak RSS did not grow:

| Peak RSS (MB) | B (Y1 / Y2) | C (Z1 / Z2) |
|---|---|---|
| Mixed2048, recording on | 912 / 958 | 873 / 865 |
| Mixed2048, recording off | 872 / 869 | 865 / 869 |

### Matched physical repeat (B-C-C-B)

B is `e12ccefb5` (before convergence) and C is `47989a393` (converged). Both use the same
local native DLL (`837ae89a…`), because the memo is GDScript-only. Arms ran Y1, Z1, Z2,
Y2, with all 16 processes passing.

| Mixed2048 Restore (ms) | Y1 | Z1 | Z2 | Y2 |
|---|---:|---:|---:|---:|
| Memo hit flag | n/a | 1 | 1 | n/a |
| Main synchronous request, on / off | 334 / 327 | 22 / 22 | 22 / 23 | 256 / 325 |
| · request assembly (authored-run compilation) | 316 | 3.3 | 2.8 | 242 |
| Worst frame during the case, on / off | 346 / 341 | 84 / 81 | 72 / 81 | 265 / 333 |
| Draw-gap p95, on | 20.0 | 20.9 | 21.8 | 21.2 |
| Owner admission = first coherent draw, on | 920 | 562 | 628 | 838 |
| Owner admission, off | 1026 | 605 | 630 | 827 |
| Native preparation | 323 | 315 | 336 | 293 |
| Native commit | 79 | 82 | 78 | 81 |

Wave512 Restore: Main request 43/37 → 11/10 ms, worst frame 50/42 → 21/23 ms and
admission 271/242 → 191/186 ms.

**What improved.** Only the synchronous Main request compilation, which precedes
admission and is part of the owner-observed interval. Native preparation and commit are
unchanged within spread. The memo removed a 240–330 ms single Main frame, so the worst
frame of a Mixed2048 Restore now matches ordinary Place/Reset (70–95 ms). Restore
admission fell by about the removed compilation. Place and Reset do not compile runs
(flag −1), so their admissions are not expected to change. The C arms' 530–665 ms sit
inside the B arms' 555–812 ms spread. Y1, the first arm, was a slow outlier on every
case, with native preparation 432–456 ms against 293–360 elsewhere.

**Cold and warm.** In these processes the startup install compiles the start (cold), so
every later unchanged Restore is warm (flag 1). A cold compilation costs what B's
Restore did: 240–330 ms physical, or 246–326 ms headless in the memo test against
25–83 µs warm. A cold compilation still happens on the first install of a start and on
a Restore after an authored edit.

### Residual bottlenecks after convergence

Every Mixed2048 Place, Reset and Restore now freezes physics for about 0.53–0.67 s
(first coherent draw is the same), with no Main frame above about 95 ms:
- Native preparation is about 290–355 ms. Candidate facts capture (mostly its
  `physical_state_hash`) and the retained-World hash take about 60 ms each.
- The commit turn is about 120–150 ms: guard 61 ms, World release 20 ms and evidence
  re-observation 33 ms.
- Host evidence observation is about 30 ms; Main terrain install about 17 ms.

## Residuals and unresolved findings

The ranked follow-up research (exact hash acceleration, evidence file hashing and
retired-World release) is in [WB800-05 research](2026-11-29-wb800-05-fingerprint-admission-research.md).
Its first item, exact zero-run FNV-1a for the physical fingerprint, landed in WB800-06A
(`6fedc4f44`, [transition and qualification](2026-11-30-world-physical-hash-zero-run-transition.md)).
That record has identical digests, a permanent per-byte oracle in the main, sanitizer
and Wave native test builds and the MSVC qualification (the exact target list is in
the record), and 57.6 → 18.0 ms per Wave Mixed2048 hash under the production clang
toolchain. Its physical spawn effect is not yet measured; that waits for the combined
B-C-C-B.

- Mixed2048 owner admission is about 0.57–0.60 s per spawn (from 0.93–1.05 s), against
  the 250 ms maximum objective. Latest measured build (`db31294df`, W1/W2 medians,
  recording on): native preparation 295–305 ms, made up of:
  - candidate facts capture 81–86 ms (mostly its `physical_state_hash`)
  - retained-World `physical_state_hash` 58–59 ms
  - builder cell install 59–61 ms
  - input map/tuples 29–30 ms
  - candidate owner sample 21–23 ms
  - builder payload capture 23–26 ms
  - ledger 10 ms
  - setup 7–8 ms

  Host evidence observation adds 29 ms and the terrain step 4 ms. On Main, terrain
  install is about 17 ms (two frames).

  `physical_state_hash` is a byte-serial FNV-1a in protected `world_pressure.inc`. Its
  value is identity, so it cannot be accelerated without an identity transition. It runs
  three times per spawn: candidate capture, retained guard and commit guard.
- **Commit turn (unresolved, now timed directly).** About 123–150 ms, waiting on its own
  work: pickup takes 0.4–2 ms. Native commit is 80 ms, made up of the retained-World
  guard (61 ms, measured), the release of the replaced World (20 ms) and the swap
  (0.1 ms). Host evidence re-observation is 33.5 ms and the first snapshot about 13 ms.
  The guard and re-observation are ownership/evidence decisions. Moving the World
  release off the commit turn is a separate design question.
- **Main-side stall (resolved for unchanged Restore, WB800-04).** The converged memo
  removes the 240–330 ms `Setup.rectangles` frame from Restore of an unchanged start. A
  cold compilation remains on first install and after an authored edit.
- **Runtime publication dependency.** The committed runtimes predate these native
  changes. The latest hosted Art Workbench Windows campaign passed its behavioural checks
  but failed packaging on stale runtime provenance. That failure is the expected gate,
  and was not bypassed. `check_repository.py` and the Godot/provenance gates need a
  source-matched runtime publication before any merge.
- **Hard-surface bit-copy boundaries (resolved, WB800-03).** `World::copy_hard_surface_bits`
  now validates host-representable word count and height, destination capacity and
  last-included coordinates before writing, and traverses by offset. The pre-fix 32-bit
  divide-by-zero and the 64-bit signed `end_x` overflow were both reproduced; see the
  [transition record](2026-11-29-world-hard-surface-bits-transition.md).
- **CI discovery.** `test_native_sha256_paths` and the extended
  `test_liquid_physical_transaction` are found by `run_godot_regressions.discover_cases()`
  (glob `godot/tests/test_*.gd`, 566 cases). Both are Windows-applicable, so hosted Linux
  and Windows regression shards include them without explicit listing. Draft PRs suppress
  those expensive gates until Ready. A separately curated PUBPRES or owner qualification
  campaign selects its own cases and would need to name them explicitly.
- **Diagnostic coverage gaps.** The diagnostic regressions drive ordinary
  `scenario_reset` showcase definitions only. They do not directly alternate tower,
  water and Workbench hosts, and do not run the persistent resident-host path. They call
  `_apply_lab` through a test helper that bypasses the worker loop, so the latch that
  clears `_admission_host`, `worker_apply_finished_at_usec` and the snapshot-publication
  hand-off are not exercised in a Godot regression. The latter are covered only by the
  physical spawn witness rows. The tower and water host fix is established by
  inspection and those existing paths' own tests, not by a diagnostic assertion.
- **Measurement method.** Physical timings used local llvm-mingw DLLs (not CI custody)
  through a scratch custody wrapper. The witness records draw callbacks, not scanout, and
  these are bounded witnesses, not five-minute owner acceptance.
