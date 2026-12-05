# PERF-ENGINE-001D: production-candidate handover packages (30 November 2026)

> **Status (closure, 30 Nov 2026):** Current with `handover-001E-production-candidates.md`. Final dispositions are in `PERF-ENGINE-001-FINAL.md` §3; the machine-readable form is `integration-manifest.json`.

Research / Draft / HOLD. These are three independently consumable candidates against accepted
main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Each is a reproducible patch script that
asserts its anchors are unique and changes nothing else.
- **Builds:** local builds on the CI compile line (llvm-mingw clang 23.1 `-O3 -DNDEBUG`
  GDExtension; WSL g++ 13.3 for sanitizers). They are not CI custody.
- **Scope:** no frozen delivery branch was touched, and no runtime was published.

## A. Wave v2: exact Wave Flow cold-start and mask acceleration

**Patches,** applied in order to `native/` with `python <patch> <tree>`:
1. `patches/patch_wave_nowet.py` (W1)
2. `patches/patch_wave_colmask_v2.py` (W2v2)
3. `patches/patch_wave_trim.py` (W3)
4. `patches/patch_wave_fluxapply_v2.py` (W4v2)

The reference diffs are `W1-W2v2-W3-W4v2-world_wave.inc.diff` and `W2v2-world.cpp.diff`. Since
those diffs were taken, W2v2 sizes its arrays only in Wave Worlds; the change is shown in the
patch script.

**Touches** `native/src/world_wave.inc` and `native/src/world.cpp` (`TransientObstacleState`
storage, `configure_transient_obstacles` / `clear_transient_obstacles`).

**Semantics.** None change: there is no identity, hash, format or law change, and every new mark
is derived and never hashed or serialized. Full reasoning is in `wave-coldstart-and-lockstep.md`
§2 and `lockstep-and-wave-qualification-001C.md` §3.

**Qualification:**
- **Differential oracle:** 22 cases plus worker variants, 48/48 on 8 channels every tick from
  construction (`oracle-v2-channels.jsonl`). The channels are physical, state, both liquid
  projections, quantity, actor forces, render dirty chunks and activity.
- **Native suites:**
  - Wave flow, spill, empty-derived and body-boundary pass plain and under ASan+UBSan.
  - TSan is clean for flow and the extremes regression; the spill TSan result is in the
    qualification log.
  - The CI pf-gas aggregate, which includes `test_ballistic_water`, passes 192/192 on base and
    v2.
- **Signed limits:** `tools/perf_engine/wave_mask_extremes.cpp` is clean under UBSan on v2 and
  reproduces the v1 overflow.

**Allocation:**
- Two `uint64` per mask column (16 B × mask width), allocated at mask configuration in Wave
  Worlds only.
- One `uint8` per column per chunk (`nowet`, 128 B per chunk), included in the Wave memory
  accounting.
- Non-Wave Worlds allocate nothing new.
- There is no tick-time allocation.

**Measured gains:**

| Measure | Before | After |
|---|---|---|
| Headless Mixed2048 cold, 5 bodies | 31.6 ms | 9.4 ms (−70%) |
| Headless Mixed2048 cold, no bodies | 18.5 ms | 9.1 ms (−51%) |
| Headless Mixed2048 settled, 5 bodies | 11.6 ms | 9.3 ms (−20%) |
| Headless Wave512 cold | 2.0 ms | 1.5 ms (−25%) |
| In-game cold tick (Mixed2048) | 33–38 ms | 12–14 ms |
| In-game settled tick (Mixed2048, Wave512) | — | −25% / −31% |
| Mixed2048 whole-process CPU | — | −18% |

**Production work remaining:**
- CI-custody native, GDExtension and Godot matrices (Windows MSVC and Linux).
- Keep `wave_oracle.py` and `wave_mask_extremes.cpp` as regressions.

## B. L1: timer-resolution-independent worker polls

**Patch:** `patches/patch_lockstep_l1_standalone.py`, applied to a clean tree. It has no
dependency on the scratch tracing instrumentation. Reference build: app `e36285c2` (scratch
clone), DLL `ed115112…`.

**Touches** `godot/native_extension/cyber_native_cell_world.{hpp,cpp}` (one static method) and
three `OS.delay_usec` poll sites in `godot/scripts/simulation_worker.gd`.

**Mechanism.** The process's Windows timer resolution lapses intermittently mid-run; the trigger
is **not identified** and remains open. When it does, each `Sleep(1)` poll lasts 7–15 ms and a
published body sample waits for the pacing deadline, so physics plateaus at 30–45 steps/s.

**What L1 changes:**
- Each poll uses a high-resolution waitable timer (Windows 10 1803+).
- The timer is a `thread_local` RAII handle, closed when its thread exits. If creation fails,
  that thread falls back to `sleep_for` permanently.
- The duration is clamped to [0, 1 s] before conversion to 100 ns units.
- Every other platform uses `std::this_thread::sleep_for`.
- Predicates, deadlines, one tick per sample, coupling-only rules and ownership are unchanged.

**Qualification:**
- **Graphical:** 58–60 physics steps/s in all 12 windows, against 41–60 for base scheduling
  (`lockstep-pace-arms.jsonl`; this used the earlier scratch variant with identical poll
  behaviour).
- **GDScript, 85 tests:** the Workbench, coupling, worker and render-cadence tests were run
  headless, standalone L1 against pristine main (`suites/gdscript-85-l1s-vs-base.txt`). The
  outcomes are identical: 7 pre-existing apparatus failures in both arms, with no L1-only
  failure.
  - A base-only `flatten_owner_failure` failure comes from a recovery save left in the shared
    user-data folder (ordering).
  - `sample_idle` gives 58/58 on both arms with its selector.
- **Coverage:** these include pause, Step, reset, scene replacement, independent clocks
  (timer-paced operation) and physics pacing phases. The graphical witness exercised Place,
  Restore, Reset and replacement with recording on.

**Not yet evidenced:**
- Recording-off graphical runs.
- Idle and active CPU cost of L1 against base. Polls are finer (0.56 ms against about 1.8 ms),
  so the waiting worker wakes more often; whole-process CPU in the 2×2 runs did not separate
  OL from OO within noise.
- **No zero-power-overhead claim is made.**
- Handle lifetime across many worker creations: RAII closes each handle on thread exit by
  construction, but no long churn test was run.
- Linux.

**Alternative: H2** (`patches/patch_lockstep_h2_timer_optout.py`), a process-local opt-out of
Windows timer-resolution throttling. It is a smaller change, but it keeps a 1 ms timer for the
whole process even while hidden.

## C. EP1v2: parallel 8-bit epoch-wrap clear

**Patch:** `patches/patch_epoch_ep1_v2.py`, which touches `World::begin_tick` in
`native/src/world.cpp`.

**Change.** Pool tasks clear the dense chunk directory in parallel; resident chunks outside the
window are cleared on the owner thread.
- **Window membership:** decided with unsigned conversion before subtraction.
- **Verify mode:** `CYBERSAND_EPOCH_CLEAR_VERIFY` checks that each in-window resident chunk is
  listed exactly once and that every resident cell's epoch is 0.
- **Fallback:** without a pool, or with a directory under 64 slots, the original serial loop
  runs.

**Qualification:**
- `tools/perf_engine/epoch_wrap_sparse.cpp`: a dense reserved block plus sparse resident chunks
  far outside the window, including near both signed limits, with active Sand, run for three
  wraps (800 ticks).
  - Per-tick physical hash identical to base at 1, 4 and 12 workers.
  - Verify build clean; ASan+UBSan with verify clean; TSan clean.
- Channel parity across two wraps on Mixed2048 and Mixed1024 with drips, and on sand rain.

**Measured.** The wrap tick on settled 2048 falls from 5.4–8.5 ms to 4.0–4.8 ms. Its excess
over the median tick falls from 3.8–6.8 to 2.3–3.0 ms, about half the hitch every 256 ticks.

**World lifetime.** EP1 only borrows the pool for the duration of one `begin_tick`; no new
lifetime state.

## Application order and independence

- **Independence:** A, B and C touch disjoint code (Wave inc and transient-obstacle storage;
  GDExtension and worker GDScript; `begin_tick`) and can land independently, in any order.
- **Combined:** the combined experimental build is A+B+C (section 8 of the 001D report).
