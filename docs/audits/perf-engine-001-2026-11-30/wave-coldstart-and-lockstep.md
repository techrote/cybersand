# PERF-ENGINE-001B: Wave cold-start acceleration and the lockstep phase finding (30 November 2026)

> **Status (closure, 30 Nov 2026):** Historical (001B). Current dispositions and figures are in `PERF-ENGINE-001-FINAL.md`.

Research / Draft / HOLD. Base: accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c` (native
source). Machine: owner Windows 11, Ryzen 5 5600X (6C/12T), TITAN RTX.
- **Builds:** local, using llvm-mingw clang 23.1 `-O3 -DNDEBUG` (the GDExtension compile line and
  the static harness) and g++ 13.3 for profiling. None of them is CI custody.
- **Scope:** no production source was changed and nothing was admitted. PR #800 and PR #797 are
  untouched.

## 1. Result

In a cold World (the first ticks after Place, Reset or Restore), Wave spent most of its time on
rows that provably could not change. The candidate chain W1–W4 removes that work exactly:

| Workload, headless, 6 workers, interleaved runs | Main | W1–W4 |
|---|---|---|
| Mixed2048 cold (ticks 0–90), 5 bodies | 45.5–46.3 ms p50 | **13.5–13.9 ms** |
| Mixed2048 cold, no bodies | 22.0–22.4 ms | 12.9 ms |
| Mixed2048 settled (after 200 ticks), 5 bodies | 9.9–10.1 ms | 8.2–8.7 ms |
| Mixed2048 settled, no bodies | 7.6–8.0 ms | 7.6–8.0 ms (no change) |
| Wave512 cold / settled, with and without bodies | 1.2–1.9 ms | 1.3–1.6 ms (within noise or better) |

During this campaign the machine ran slower than in the earlier session (Main cold took 46 ms
here against 29–31 ms earlier), so only the interleaved pairs above are comparable. The cold
column pass fell from 28.6–29.3 ms to 6.5–6.6 ms (`timing-w4-headless.txt`).

**In game**, from a graphical B-C-C-B with the same local compile line
(`graphical-bccb-w4*.json*`):
- The heavy ticks are gone. Native tick p95 fell from 34.5–34.6 ms to 12.1–14.0 ms; max fell from
  38–40 ms to 14–17 ms.
- In the good C run, native ticks reached 59/s by second 4–5 after the spawn. Main reached that
  by second 8–9 in its good run.

Physical steps/s did **not** improve consistently, because a second limiter, unrelated to tick
cost, governs half of the runs (section 4).

## 2. Candidates

All four are scratch patches applied in order to `native/src/world_wave.inc` of `2e8d81dd9`:
`patches/patch_wave_{nowet,colmask,trim,fluxapply}.py` and the unified diff
`patches/W1-W4-world_wave.inc.diff`. The LF SHA-256 of the resulting file is `32f47aeb…a6cb`.

- **W1, the `nowet` certificate.** A derived per-column mark, never hashed or serialized:
  - 0 = unknown;
  - 1 = no Water or Oil, and the weight/meta are current;
  - 2 = additionally all Empty.

  It is set only by a full column computation of a fully included column without body rows. It
  is cleared exactly where the hashed `dry` mark is cleared (`dry_reset` processing and
  `wave_write_mass`). A masked column that is inert in every chunk of its group is skipped,
  reproducing exactly the full path's authoritative writes:
  - the masked dry mark 0;
  - the retirement of the clean and empty certificates for non-Empty material.

  Flux faces that are inert on both sides under a mask take the existing dry-face store of 0.
- **W2, per-column body rows.** The occupied mask was one rectangle around all bodies. Five
  spread bodies therefore made about three quarters of the canvas "body columns". W2 keeps a
  conservative occupied row interval for each mask column, built from the same
  `occupied_indices`. It is used for W1's body test and for the probe loop, which skips only
  lookups that are known to return 0.
- **W3, inert-prefix trim.**
  - **Why it matters:** a cold World solves every chunk, so each strip is a 16-chunk,
    full-height group. In the cold window, 86% of the processed chunk segments were the inert run
    above the Water (`diagnostic-patches/patch_seg_stats.py`).
  - **Settle:** a prefix row with zero carried overfill neither gives nor receives. That is
    checked at run time; if carry reaches the prefix, the prefix is loaded and settled exactly as
    before. This fallback is exercised: 58 times in 300 Mixed2048 ticks, and in the U-tube
    adversary.
  - **Heads:** after any inert row, the heads state depends only on that row. The two boundary
    rows are always loaded so the Oil-lid look-behind sees true values.
  - **Support and depth passes:** these produce nothing in rows without Water.
  - **Scatter:** for the prefix it reproduces only the dry/nowet marks and the clean/empty
    bookkeeping.
  - **Topology:** groups, tasks, rounds, faces and solve-set membership are unchanged.
- **W4, all-dry half.**
  - **Flux:** when every face of a fully included half is dry, the flux pass row-fills zeros,
    which is exactly what the per-face loop would store, and records a tick-local
    `flux_zeroed[half]`.
  - **Apply:** apply skips only rows whose incoming boundary face is 0. Every other face is 0,
    so nothing could change in those rows.

**Never done.** Quiet counters are not pre-settled, chunks are not removed from the solve set,
and nothing about hashing or serialization changes. `wave.quiet`, `woken`, `clean`, `dry`,
`dry_reset`, flux, weight and meta all evolve exactly as before.

**Prototype debt for a production mission:**
- W2's per-column arrays are resized on the first prepared tick after the mask width changes.
  They should instead be sized in `configure_transient_obstacles`, so that no tick-time
  allocation occurs.
- The diagnostics counters `solved_chunks` and timing are unchanged in meaning. Per-phase
  nanoseconds legitimately fall.

## 3. Differential qualification

`tools/perf_engine/wave_oracle.py` runs the **unmodified Main harness** as the independent
control (it contains none of the candidate classification) and the candidate with identical
arguments.
- **What is compared:** a `physical_state_hash` after **every tick from construction**. That hash
  covers cells, the Wave sidecar and the quiet/woken/clean/dry/dry_reset state. The first
  divergent tick is reported.
- **Verify build:** the candidate compiled with `CYBERSAND_WAVE_VERIFY_NOWET` computes everything
  in full. It terminates if a claimed-inert column, face or prefix (with zero boundary carry)
  would change weight, meta or mass.
- **Worker counts:** variants 1, 3 and 12 are compared against the 6-worker Main run.

The 20 cases (`oracle-w3.jsonl` and `oracle-w4.jsonl`, both **44/44 parity, 0 verify
terminations**) cover:
- Mixed2048 with 5 stationary bodies, 5 moving bodies, and no bodies;
- selected-region clipping (`--region`), on both Mixed2048 and the adversary;
- owner-edit Water drips into dry sky columns;
- the adversary scene:
  - a U-tube whose surface sits on the chunk boundary, pushing overfill into an empty prefix;
  - Oil on chunk-boundary rows;
  - Oil floating on an open basin;
  - a slab falling through empty chunks onto dry Sand/Stone;
  - Sand piles;
- the plain Wave tunables (no spill or ballistic) and the gameplay bundle (spill and ballistic);
- legal boundary values: `sleep_after` 1 and 3600, `wake_peak` 0 and 65535, substeps 1 and 8;
- Wave512 dams, with and without moving bodies;
- the waterwall (3 substeps, spill, ballistic) and the mixed owner scene;
- the moving gameplay dam.

**Gaps:**
- Sanitizers and TSan were not run.
- The existing native Wave regression suite (`native/tests`) was not run against the candidate.
- Save/restore is not exercised: Wave Worlds refuse physical serialization, so no format is
  affected.
- Both liquid comparison projections are not separately compared; they derive from the hashed
  state.

## 4. Second limiter: a 30 Hz lockstep phase lock (open)

The four graphical arms split into two modes. The split is independent of the DLL:

| Arm | Native ticks/s (s 6–12) | Tick p50 | Worker idle between ticks |
|---|---|---|---|
| C1 (W1–W4) | 59 | 6.3 ms | 6–10 ms |
| B2 (Main) | 58 | 9.8 ms | mostly 6–10 ms |
| C2 (W1–W4) | 20 → 42 | 7.6 ms | **20–24 ms or 36–40 ms** |
| B1 (Main) | 33–38 | 9.8 ms | **36–40 ms** |

In the bad mode the worker finishes a short tick and then idles for one or two extra physics
frames before its next tick. Rapier holds on `native_sample`, so physics locks to about 30 or
40 steps/s.

**Ruled out:**
- **Windows sleep granularity.** `sleep_probe.cpp` shows `Sleep(1)` takes 13.5–16.5 ms in a
  process without a timer request. But Godot holds a 1 ms period: `OS.delay_usec(250)` takes
  2.0 ms headless, windowed and minimised (`godot_delay_probe_min.gd`).
- **Candidate H2** (a process-local timer-throttling opt-out) is therefore **rejected**
  (`patches/rejected_patch_timer_h2.py`).
- **Minimised-window witnesses are not a valid apparatus.** The witness never spawns and Rapier
  barely steps.
- **Render snapshot generation.** Generation follows almost every tick in both modes, about
  0.2 ms after completion, so it does not discriminate between them.

**Interpretation.** The pacing comment in `simulation_worker.gd` already describes this class of
problem: a free-running timer drifts in phase against the physics frame and misses alternate
frames. In the bad mode the fresh-sample wake evidently does not happen promptly in some phase
alignments. The run-to-run swings the owner reported (35 against 59 steps/s) are a mixture of
this phase lock and the cold-start cost addressed above.

**Next step.** In a scratch application copy, timestamp every worker-loop phase: wake reason,
sample observed, prepare, tick, publish and wait entry/exit. Timestamp Main's sample publication
and hold decisions alongside. Then reproduce both modes in a B-C-C-B with `harness12`. Any fix
is a scheduling change only: one tick per sample, with deterministic material results.

## 5. Reproduction

1. Build the harness with
   `wsl -d Ubuntu-24.04 bash tools/perf_engine/build_bench.sh <tar of native+tools/perf_engine> <label> <out>`.
   Add `BENCH_DEFS=-DCYBERSAND_WAVE_VERIFY_NOWET` for the verify build.
2. Apply the candidates to `git archive 2e8d81dd9 native` with
   `python patches/patch_wave_<name>.py <root>`, in the order nowet, colmask, trim, fluxapply.
3. Run the oracle:
   `python tools/perf_engine/wave_oracle.py <main exe> <cand exe> --verify <verify exe> --out <file>`.
4. For in-game runs, build the GDExtension from `native` plus `godot/native_extension` with the
   CI compile line. Then run the PUBPRES spawn witness with a 12 s `settle_end` (a scratch git
   copy of `tools/`, used as the witness root). Analyse with `spawn_timeline.py` and
   `lockstep_latency.py`.
