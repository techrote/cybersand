# PERF-ENGINE-001C: lockstep cadence recovery and Wave v2 qualification (30 November 2026)

> **Status (closure, 30 Nov 2026):** Historical (001C). Current dispositions and figures are in `PERF-ENGINE-001-FINAL.md`.

Research / Draft / HOLD. Base: accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
- **Machine:** owner Windows 11, Ryzen 5 5600X (6C/12T), TITAN RTX, Godot 4.7-stable.
- **Builds:** all DLLs and harnesses are local builds on the CI compile line (llvm-mingw clang
  23.1 `-O3 -DNDEBUG`); sanitizers used WSL g++ 13.3. None of them is CI custody.
- **Application source:** application changes live only in scratch git clones, and #800 and
  #797 are untouched.

## 1. The intermittent 30 Hz lockstep plateau: root cause

**Apparatus.** The existing bounded Workbench pose trace (`begin/finish_workbench_pose_trace`:
Main callback, Rapier hold and step, worker `native_tick`, physics and render publication)
was captured for every 12 s witness window by a scratch witness fixture (`harness12`
`c43b7b2`). One scratch worker diagnostic was added (`diagnostic-patches/patch_trace_pace.py`,
app clone `9aac6c2b`): a `pace_wait` event for each sample-fenced pacing wait, carrying its
entry and exit time, deadline, poll count, exit reason, and the sample identities seen by
`_workbench_owner_work_pending`.

**Transaction decomposition** (`tools/perf_engine/lockstep_transaction.py`):
1. **A:** Main publishes sample s, at the end of `rapier_step(s-1)`.
2. **B:** the worker starts `native_tick(s)`.
3. **C:** the native tick completes.
4. **D:** `physics_publication(s)` is published.
5. **E:** `rapier_step(s)` consumes the sample.

| Mode | A→B worker start | B→C tick | C→D publish | D→E consume | Cycle p90 |
|---|---|---|---|---|---|
| Good | 2.2 ms | 6 ms | 1 ms | 5–7 ms | 16 ms |
| Bad | 6.5–7 ms (p90 15 ms) | 6–7 ms | 1 ms | 4–5 ms | **32 ms** |

**Attribution.** Main publishes promptly and consumes promptly, so cases 1 and 4 are excluded.
In bad cycles the worker did no traced work between A and B; it sat in the pacing wait. The
`pace_wait` events show:
- **Deadline exits with a sample waiting:** most bad waits exit on the **deadline** while an
  already published, unprepared sample is on offer. That sample had been published up to 16 ms
  earlier (median age 7.5–10.6 ms in bad windows, against 1.6 ms in good ones).
- **Few polls:** those waits made only **1–2 polls in about 15 ms**. Each
  `OS.delay_usec(250)`, which is `Sleep(1)` on Windows, took **7–15 ms**, against 1.8 ms in good
  windows (`pace_wait_report.py`).
- **Mid-run switching:** the state changes during a run. Base-scheduling arms switch between
  1.75 ms and 7–14 ms polls from one spawn window to the next.

This is case 2, "published but not promptly observed". It is caused by the effective Windows
timer resolution of the Godot process lapsing intermittently. The existing rebase mitigation
handles phase drift of the timer deadline, but it cannot help when each poll sleep itself
lasts most of a frame.

**Withdrawn conclusion.** In 001B I rejected H2 using a minimised-window probe that did not
reproduce the lapse. The in-run measurement above is new evidence, and that rejection is
withdrawn. I did not determine what makes Windows stop honouring Godot's 1 ms request; display
power-off or occlusion during unattended runs is plausible but was not proven.

## 2. Corrections

- **L1** (`patches/patch_lockstep_l1_precise_wait.py`): adds
  `CyberNativeCellWorld.precise_delay_usec`, a per-thread **high-resolution waitable timer**
  (`CREATE_WAITABLE_TIMER_HIGH_RESOLUTION`) with a `sleep_for` fallback. The worker's three short
  poll sleeps call it.
  - **Unchanged:** predicates, deadlines, sample fencing (one native tick per sample),
    coupling-only rules, actor and manual-step ownership, and the Rapier owner. Only the poll
    granularity changes.
  - **Prototype debt:** the per-thread handle lives for the thread's lifetime.
- **H2** (`patches/patch_lockstep_h2_timer_optout.py`): a process-local
  `SetProcessInformation(ProcessPowerThrottling)` call that keeps honouring the timer
  resolution. It needs no elevation and changes no machine-wide setting.

**Interleaved arms** with W4 Wave and traces, two each (`lockstep-pace-arms.jsonl`), measured
over 12 windows per arm:

| Arm | Physics steps/s per window | Poll sleep p50 |
|---|---|---|
| Base scheduling | 41–60, switching mode mid-run | 1.75 ms or 7–14 ms |
| L1 | **58–60 in every window** | 0.56 ms |
| H2 | **58–60 in every window** | 1.77 ms |

**Recommendation: L1.** It works whatever the OS timer policy is. It doesn't keep a whole-process
1 ms timer while the game is hidden, so it carries no power cost. It also polls about three
times more finely: a sample waits 1.2 ms before it is noticed, instead of 1.6 ms. H2 is a smaller
change; I record it as the alternative.

**GDScript worker and lockstep suites** (`suites/gdscript-lockstep-l1.txt`):
- The 11 suites have identical results for L1 and base scheduling: `test_coupling_lockstep`,
  `_desktop` and `_semantics`, plus `render_ack_deadlines`, `independent_clocks`,
  `owner_deadline`, `physics_pacing`, `physics_publication`, `sample_idle`,
  `render_cadence_worker` and `physics_causal_trace`.
- `test_workbench_sample_idle` reports 58 checks, 0 failures, once
  `CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE=1` is set; without it the test refuses its precondition
  in both arms.
- The witness exercised Place, Restore, Reset, scene replacement and recording-on with every
  arm, and all exited 0.

**Not separately exercised:** pause/Step/shutdown under trace, timer-paced operation with
`sample_wake` off, Linux, and recording-off.

## 3. Wave v2: corrective qualification

**v2 chain:** W1 + **W2v2** + W3 + **W4v2**. Patches are in `patches/`; the diffs are
`W1-W2v2-W3-W4v2-world_wave.inc.diff` and `W2v2-world.cpp.diff`.
- **W2v2 coordinate safety:** column intervals are stored as mask-local `[first, last)` offsets
  (uint64, `last ≤ height`), so no global endpoint is formed. Strip intervals come from the
  existing overflow-safe `wave_clip_mask_axis`.
  - **Regression:** UBSan on `tools/perf_engine/wave_mask_extremes.cpp` (mask and body rows at
    INT64_MAX and INT64_MIN) reproduces the v1 defect:
    `world_wave.inc:1704: signed integer overflow: 9223372036854775807 + 1`. v2 and base are
    clean, and the per-tick hashes of base, v1 and v2 are identical.
- **W2v2 allocation:**
  - The arrays live in `TransientObstacleState` and are allocated in
    `configure_transient_obstacles` before any mask state is mutated, bounded by the dense
    `body_ids` field.
  - The per-tick rebuild resets and refills only the columns of occupied cells.
  - `clear_transient_obstacles` resets its columns.
  - There is no tick-time allocation.
- **W4v2 verification coverage:** `CYBERSAND_WAVE_VERIFY_NOWET` now runs the original flux and
  apply loops for every claimed all-dry half or row. It terminates if any claimed face ends
  non-zero or a claimed apply row produces a delta. The W1 and W3 claims were already verified
  against full computation.
- **`nowet` invalidation audit.** `dry_reset` is set only by `wake_wave_chunk`, which is reached
  from `mark_cell_dirty`, per-chunk job effects, mask set/clear, coverage transitions and
  adhesion changes. `dry` is cleared only in `wave_write_mass`. `nowet` is cleared at exactly
  those points, so it relies on exactly the contract the existing unmasked `dry` shortcut
  already relies on. A new or restored chunk starts with `nowet` at 0, and the Wave memory
  accounting now includes it.
- **Native suites:** `test_wave_flow`, `test_wave_spill`, `test_wave_empty_derived` and
  `test_wave_body_boundary` pass plain and under ASan+UBSan for base, v1, v2 and v2-verify
  (`suites/`).
  - **TSan:** `test_wave_flow` (34 tests) and the extremes regression are clean on v2. WSL2
    needs `setarch -R` for TSan.
  - **Gaps:** `test_ballistic_water` has no `main` (CI links it into an aggregate) and was not
    run separately. TSan for `test_wave_spill` was not repeated after the ASLR fix.
- **Differential oracle** (`tools/perf_engine/wave_oracle.py`):
  - **Coverage:** 22 cases plus worker-count variants, now including **mask relocation**. The
    mask is re-configured and the bodies restamped mid-run, with and without moving bodies and
    drips.
  - **Channels:** each tick compares **8 separate channels**:
    - the physical hash;
    - `state_hash`;
    - **both liquid comparison projections** (PressureVariantEquivalenceV1 and
      QuiescentPhysicalContentV1), compared separately;
    - World Water quantity;
    - per-body contact count and contact and ballistic impulses (actor forces);
    - the render dirty-chunk stream;
    - activity: active chunks and blocks, scheduled cores, moved and visited cells.
  - **Result:** **48/48 parity** on all channels from construction (`oracle-v2-channels.jsonl`),
    and 48/48 on the physical hash with the previous harness. Verify builds never terminated.

**Ablation** (headless, 6 workers, interleaved means; `ablation-headless.txt`):

| Mixed2048 | Main | W1 | W1–W2v2 | W1–W3 | **v2 (W1–W4v2)** |
|---|---|---|---|---|---|
| Cold, 5 bodies | 31.6 ms | 33.1 | 27.9 | 14.7 | **9.4 ms (−70%)** |
| Cold, no bodies | 18.5 ms | 18.8 | 17.7 | 9.3 | **9.1 ms (−51%)** |
| Settled, 5 bodies (4 repeats) | 11.6 ms | — | — | 9.5 | **9.3 ms (−20%)** |
| Wave512 cold, 2 bodies | 2.0 ms | 1.8 | 1.6 | 1.5 | **1.5 ms (−25%)** |

**Recommended production candidate: the full v2.** Every stage contributes:
- W3 carries the bulk of the gain.
- W4 adds a further 36% cold with bodies.
- W2v2 is worth 10–12% cold with bodies, and W3 needs it to trim columns under a mask.
- W1 is the certificate that W2–W4 build on.

## 4. Combined graphical 2×2

Arms (`graphical-2x2-*.jsonl`):
- **O** = original Wave; **W** = Wave v2.
- **O\*\*** = original scheduling (scratch app `9aac6c2b`, trace diagnostic only); **\*L** = L1
  (app `0691d519`).
- **DLLs:** OO `f1a1420e`, WO `eafd3d38`, OL `a85a78c9`, WL `fb01bf38`.

**Mixed2048**, two runs per arm in rotating order, two 12 s spawn windows each. Cold is
seconds 0–3 after admission; settled is seconds 6–12.

| | Cold steps/s | Cold ticks/s | Cold tick p50 / p95 / max | Settled steps/s | Settled tick p50 / p95 | CPU cores | Peak RSS |
|---|---|---|---|---|---|---|---|
| OO | 38.8–39.0 | 17.3 | 33.2 / 37.5 / 42 ms | 58.0–58.8 | 10.0 / 11.8 ms | 2.42–2.45 | 960 MB |
| OL | 38.8–39.3 | 17.0–17.5 | 34.6–38.1 / 42 / 47 | 50.0–58.2 | 10.3–11.7 / 12.2–13.3 | 2.39–2.42 | 955–962 |
| WO | 44.8–56.0 | 24.7–40.5 | 11.8–14.4 / 13.9–15.4 / 26–31 | 59.3–60.1 | 7.1–8.3 / 8.1–9.1 | 1.74–1.95 | 969–983 |
| **WL** | **52.3–54.8** | **36.5–37.7** | **12.5–12.6 / 15.2–16.2 / 28** | **59.7–59.8** | **7.6 / 9.1** | **1.99–2.00** | 965–999 |

**Wave512**, one run per arm, three windows each:

| | Cold tick p50 | Settled tick p50 / p95 | Steps/s | CPU cores |
|---|---|---|---|---|
| OO | 3.0 ms | 2.81 / 3.60 ms | 60 | 1.28 |
| OL | 3.3 ms | 2.79 / 3.57 ms | 60 | 1.27 |
| WO | 2.25 ms | 1.91 / 2.39 ms | 60 | 1.05 |
| WL | 2.17 ms | 1.95 / 2.40 ms | 60 | 1.08 |

**Reading:**
- **Wave v2 in game:** cold ticks are about 2.7× shorter, settled ticks about 25% shorter
  (Mixed2048) to 31% shorter (Wave512), and Mixed2048 uses about 18% less whole-process CPU.
  Cold Mixed2048 physics improves from 39 to 45–56 steps/s, and settled reaches 59–60.
- **Scheduling in this batch:** the Windows timer resolution never lapsed (base polls stayed at
  1.74 ms), so OL and OO are within run-to-run variance. Original-Wave cycles are tick-bound
  (p90 47 ms).
- **L1's role:** it is the safeguard that keeps the second half of the gain when the lapse does
  occur (section 2).
- **Draw cadence:** every arm held about 60 draws/s with no draw gaps over 33 ms in settled
  windows.
- **Memory:** peak RSS differs by less than 4% between arms; this is not attributed.

## 5. Recommended production missions

1. **Wave v2** (W1, W2v2, W3 and W4v2) in native Wave.
   - It changes no identity, hash or format.
   - It needs a CI-custody build, the full native matrix, Linux builds, and the oracle tooling
     retained as a regression.
2. **L1** (or H2 if a smaller change is preferred). This is a scheduling-only change in
   `simulation_worker.gd` plus one native static method.
   - It needs pause/Step/shutdown and timer-paced qualification, plus Linux.
   - It is an owner-visible design choice between L1 and H2.

## Remaining risks and gaps

- **Unknown OS trigger:** the trigger that makes Windows stop honouring the timer request is
  not identified.
- **Lapse coverage:** the 2×2 batch did not contain a lapse. L1's benefit under a lapse comes
  from the earlier interleaved S/L/H arms.
- **Run-to-run variance:** Mixed2048 runs vary by up to ±10 steps/s, and two runs per arm is a
  small sample.
- **Recording overhead:** the trace diagnostic and recording are on in every arm; their
  overhead is equal across arms but not removed.

## 6. Further stacking candidates (continued programme)

**PressureFlow 2048, settled: 67 ms per tick.**
- **Profile:** `update_water_pressure` 27%, `compute_pressure_heads` 11%,
  `pressure_lateral_gradient` 7%, `resolve_gas_topology` 6% (partly serial on the owner thread),
  plus generic `find_chunk` / `address` / `stored_material` about 22% in the g++ profile.
- **Callers:** these were attributed with the new frame-pointer caller mode of the profiler
  (`engine_bench --profile` now records one caller; `symbolize_profile.py --callers`). The
  generic lookups are mostly `update_water_pressure`'s per-cell neighbour reads.
- **PF1 (rejected, no measurable effect)** (`patches/rejected_patch_pf1_chunk_cursor.py`):
  - **Idea:** a per-cell centre-chunk cursor.
  - **Exactness:** parity holds on all 8 channels in 5 PF cases (512–2048, moving bodies,
    drips, 1/6/12 workers).
  - **Timing:** 1024 settled, 6 interleaved repeats: base 19.97 ± 0.88 ms, PF1
    20.40 ± 1.26 ms. Clang already inlines the dense-directory lookup, so the g++ profile
    overstated it.
  - **Next:** PF needs structural work, either row-wise neighbour access in
    `update_water_pressure` or parallel gas topology. That is not attempted here.

**EP1: parallel epoch-wrap clear** (`patches/patch_epoch_ep1_parallel_clear.py`).
- **Change:** the 8-bit epoch wrap clears every resident cell every 256 ticks. EP1 splits the
  dense chunk directory into 16 pool tasks, and clears out-of-window chunks serially.
- **Exactness:** physical-hash and channel parity across two wraps (600 ticks of Mixed2048 with
  5 bodies, 560 ticks of Mixed1024 with drips, 540 ticks of sand rain).
- **Wrap tick:** settled 2048, 3 runs per arm:

  | | Base | EP1 |
  |---|---|---|
  | Wrap tick | 5.4–8.5 ms | 4.0–4.8 ms |
  | Excess over the median tick | 3.8–6.8 ms | 2.3–3.0 ms |

  That is about a 50% smaller hitch every 256 ticks.
- **Owner's 10-bit epoch idea:** it would make the wrap four times rarer, but it changes cell
  identity bits and the physical hash, so it needs an identity transition. EP1 shrinks the hitch
  without that.
