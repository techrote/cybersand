# PERF-ENGINE-001: final synthesis and production handover (canonical, 30 November 2026)

**Status:** Research / Draft / HOLD. Research PR techrote/cybersand#804. Accepted-main base and
`main` at closure: `2e8d81dd9`.

**This is the canonical record.** Where an earlier report disagrees, this document and the
documents it names as current prevail. Earlier figures are kept for history and marked as
superseded (§7).
- **Machine-readable manifest:** `integration-manifest.json`.
- **Per-candidate detail:** `handover-001D-production-candidates.md` (A: Wave v2, B: L1,
  C: EP1v2) and `handover-001E-production-candidates.md` (D: ST1, E: LW1–3, F: LC1, G: PF2).
- **Latest measurements:** `results-001E.md`.

## 1. What was discovered

| Discovery | Source |
|---|---|
| **Wave cold start.** After a spawn, Wave Flow's column, flux and apply passes ran over every all-dry or inert column. With actor masks this cost 30–40 ms per tick regardless of the scene. | `wave-coldstart-and-lockstep.md` |
| **Windows timer lapse (demonstrated behaviour, unidentified trigger).** Mid-run, the process timer resolution lapses, so the lockstep worker's `OS.delay_usec(250 \| 100)` (`Sleep(1)`) waits 7–15 ms. A published sample then waits up to 16 ms and physics plateaus at about 30–41 steps/s. It was observed in-run; what triggers the lapse is not identified. | `lockstep-and-wave-qualification-001C.md` §1 |
| **8-bit epoch wrap.** Every 256 ticks the owner thread clears every resident cell, a periodic hitch. | 001C §6 |
| **Large sparse Worlds.** Three owner loops visit every resident chunk each tick (44% of samples at 16384²). | `results-001D.md` §4, `results-001E.md` §5 |
| **Windows World teardown.** Freeing many chunk blocks in hash order is superlinear on the Windows heap. | `results-001E.md` §2 |
| **Harness artefacts, corrected (§7).** Per-core job scratch was sized for every core of the canvas; the harness threshold was 8 while the game uses 2; temperature was reserved over the whole canvas. | `results-001E.md` §1 |

## 2. What was proven

**Exactness.** The cumulative native build (Wave v2, EP1v2, LW1–3, LC1, PF2) matches main on all
8 oracle channels every tick from construction in 104/104 comparisons (`oracle-001e-cumulative.jsonl`).
- **Channels:** physical hash, state hash, two liquid projections, Water quantity, body forces,
  render-dirty digest, activity counters.
- **Cases:** 47, plus worker counts 1–12, with a build carrying every verify mode.
- **Earlier separate oracles:** Wave v2 48/48 (`oracle-v2-channels.jsonl`); six candidates 87/87;
  PF2 22/22.

**Sanitizers and CI families.** The CI-equivalent native families (aggregate, ASan/UBSan, TSan,
soliding plain and sanitized) pass for main, LC1, LW1–3 with verify, and PF2 with verify
(`suites/families-001e.txt`).
- Wave suites: `suites/summary-v2*.txt`, `suites/extremes-and-tsan.txt`.
- Coordinate-extreme and epoch-wrap regressions match main under ASan and TSan
  (`suites/extremes-001e.txt`).

**L1.**
- **Steps/s:** physics holds 58–60 steps/s in every window, where base fell to 41–60
  (`lockstep-pace-arms.jsonl`, `graphical-2x2-*.jsonl`).
- **CPU:** continuous polling costs under 1% of one core.
- **Handles:** 2,000 thread lifetimes leave the handle count unchanged.
- **GDScript:** the 85 tests, run with per-test isolated user data in both orders, give
  identical outcomes to main (`suites/gdscript-85-isolated-001e.txt`).
- **The 7 shared failures are pre-existing apparatus failures, not candidate regressions:**
  `continuous_actor_pick`, `presentation_submission`, `retained_water_hold_native`,
  `running_workshop`, `water_composition`, `water_composition_native` and `wave_render`.

## 3. Disposition (frozen)

| Candidate | Disposition | Why |
|---|---|---|
| **Wave v2** (W1, W2v2, W3, W4v2) | **Land** (one unit) | Largest game-visible gain; exact |
| **L1 standalone** | **Land** | Removes the timer-lapse plateau; exact |
| **EP1v2** | **Land** | Halves the 256-tick wrap hitch; exact |
| **LW1 + LW2 + LW3** | **Land** (ordered group) | Large-World owner loops; exact |
| **LC1** | **Land** | Windows teardown −77 to −83%; exact |
| **PF2** | **Do not land for performance** | Exact, but no measured wall-time gain |
| **ST1** | **Reject** | Game already uses threshold 2; would change the receipt identity of default-config Worlds |

Previously rejected: PF1 chunk cursor, the W5 actor candidate, and H2 (L1 preferred).

## 4. Current measured performance

**Graphical, in game.** Combined `dll-full` = Wave v2 + EP1v2 + ST1 + L1 against main.
LW and LC1 were not in this build; ST1 is inert in game. Evidence: `results-001D.md` §6,
`graphical-combined-full.jsonl`.

| Mixed2048 | Main | Combined |
|---|---|---|
| Cold (0–3 s) physics steps/s | 37–38 | **57–58** |
| Cold native ticks/s | 17 | **40–50** |
| Cold tick p50 | 34 ms | **11–12 ms** |
| Settled tick p50 | 9.7–10.2 ms | **7.1–7.4 ms (−28%)** |
| Whole-process CPU (cores) | 2.1–2.4 | 1.9–2.1 |

Wave512 settled tick p50 is 2.73 against **1.96 ms**. Peak RSS is 4–10% higher, unattributed
(backlog).

**Native harness, cumulative against main, game threshold 2** (`results-001E.md` §5):

| Fixture | Main | Cumulative |
|---|---|---|
| Mixed2048 cold, 0–10 actors | 18–40 ms | **10–13 ms** |
| Mixed2048 settled | — | −3 to −28% |
| 24576², one active area (native harness, not a Workbench claim) | 20.7 ms p50 | **4.6 ms** (about 218 ticks/s), resident about **4.8 GB** |
| 16384², 1–4 areas | — | **−34 to −37%** |
| Density sweep, 16384² with 16–64 areas | — | −18 to −21% |

**Teardown** (LC1, current apparatus, `lifecycle_probe`):

| World | Main | LC1 |
|---|---|---|
| 24576² with temperature | 9.5 s | **1.66 s** |
| 16384² | 1.8 s | **0.35–0.45 s** |
| 24576² in the gigapixel matrix (island-only temperature) | 3.4–3.6 s | **0.8–0.95 s** |

**Neutral within noise:** PressureFlow (gas on and off, all variants), reactive scenes,
deferred-event stress and small Worlds.
- **Combustion, 1024² at 12 workers:** a possible 2–4% cost is **unresolved and noise-bounded**
  (10 alternating repeats: min 7.24 against 7.37 ms), not a demonstrated regression.

## 5. Remaining qualification gates (before any candidate lands)

1. Apply each patch on the actual integration base and re-run its anchors. On #797's head the
   W3 anchor fails, so it needs re-anchoring (see §6).
2. **CI custody:** run the native, GDExtension/Godot and Water families on the exact head. Local
   builds are not custody.
3. **Linux build and test** for L1's fallback path and every native candidate.
4. **LW:** `test_persistent_area_continuation` and the other separate Makefile native targets
   not covered by `family_suites.sh`.
5. **L1:** the recording-off graphical witness (not run) and a lifecycle smoke on the real
   runtime (pause, resume, Step, shutdown and World replacement).
6. **Runtime republication** of the GDExtension binary after the source transition, then the
   integrated Windows evaluator campaign (§6, mission 6).

## 6. Production mission sequence for Codex

Each mission lands one manifest entry. Before starting, check whether #800 or #797 has merged;
do not assume either has.
- **If #800 lands first:** every candidate applies textually on its head (dry run,
  30 Nov 2026). Re-qualify on the merged base.
- **If #797 lands first:** re-anchor `patch_wave_trim.py` (W3), and re-verify W4v2, before
  mission 1.

**Missions:**
1. **Wave v2.**
   - **Done:** the 4 patches are applied in order.
   - **Evidence before proceeding:** the Wave native suites plain, ASan/UBSan and TSan;
     `wave_mask_extremes`; differential oracle `--set wave` identical to the base; and a
     Mixed2048/Wave512 graphical witness showing the cold-start gain.
2. **L1.**
   - **Done:** the standalone patch is applied.
   - **Evidence before proceeding:** the 85 GDScript tests with isolated user data identical to
     the base; lockstep witnesses at 58–60 steps/s including a lapsed-timer window; a
     recording-off witness; lifecycle smoke; Linux fallback build.
3. **EP1v2.**
   - **Evidence before proceeding:** `epoch_wrap_sparse` at 1, 4 and 12 workers plain, ASan and
     TSan identical to the base; native families; oracle across at least two wraps.
4. **LW1 → LW2 → LW3.**
   - **Evidence before proceeding:** native families with all three verify modes; soliding
     suites; persistent-area continuation and save/restore tests; oracle `--set wide`; no
     settled-Mixed2048 regression.
5. **LC1.**
   - **Evidence before proceeding:** native families under the sanitizers; World replacement
     and reset tests; teardown probe on Windows (`lifecycle_probe --temp`).
6. **Combined performance qualification.** An integrated Windows evaluator campaign of accepted
   main against the complete production stack (missions 1–5):
   - Mixed2048, cold and settled, with 0, 1, 5 and 10 actors;
   - Wave512;
   - a lockstep pace witness;
   - native `interleaved_matrix.py` plans `actors`, `giga` and `density`, with
     `ENGINE_BENCH_PJT=2`.

   Report the steps/s, tick p50/p95, CPU and RSS deltas. This is the gate before default
   promotion.

**Independence:** L1, EP1v2 and LC1 can each land independently. Wave v2 (four patches) and LW
(three ordered patches) must each land as a coherent group. All native candidates edit disjoint
functions of `world.cpp`.

## 7. Superseded figures (historical records retained)

| Earlier claim | Superseded by |
|---|---|
| 001D: 24576² resident **11.9 GB**, about 21 GB estimate for 32768² | **4.8 GB** and about **8.7 GB**. The 001D runs sized the per-core job scratch for every canvas core (about 6 GB at 24576²). Tick times were unaffected. |
| 001D: 24576² **12 s** destroy, **3 s** build | Included the scratch. Current: main 3.4–3.6 s, LC1 0.8–0.95 s, build 1.4–1.6 s (island-only temperature); 9.5 → 1.66 s with full temperature. |
| 001D: 24576² 4 islands 25.3 → 10.8 ms (stack + LW1/LW2, threshold 8) | 27.5 → **9.65 ms** (4 islands) and 20.7 → **4.6 ms** (1 island) with the cumulative build at threshold 2. |
| 001D: ST1 Water 512² −50 to −60%, PressureFlow 512² −38% | True only against the library default 8, which the game never uses. **ST1 rejected.** |
| 001D: "7 apparatus failures plus 2 differing tests" in GDScript | The 2 differences were user-data contamination; with isolation, 7 shared pre-existing failures only. |
| 001E interim: "+10% combustion at 12 workers" | Noise-bounded, 2–4% at most, unresolved. |
| 001B/001C: early rejection of H2 on a minimised-window probe | Reversed by in-run evidence (minimised witnesses are invalid apparatus). |

## 8. Future research backlog (recorded, not pursued)

| Lead | Why it matters | Pointers |
|---|---|---|
| **Incremental PF_Gas topology** | `resolve_gas_topology` is serial on the owner thread and about 75% of owner samples with gas on in sealed scenes; gas on costs about 26% over gas off. | `world_pressure.inc` `resolve_gas_topology` (BFS `visit` lambda); `pf_sealed` fixture; `results-001E.md` §5, §10 |
| **PressureFlow structural redesign** | World-coordinate accessors (`find_chunk`, `address`, `stored_material`) are about 25% of PressureFlow samples. PF2's partial fix gave no wall-time gain, so a real gain needs row-wise or local-cursor kernels. | profile notes `results-001E.md` §5; `patch_pf2_local_lookup.py` |
| **Reactive tick-time allocation** | The only observed source is the open-ceiling fixture boundary (16 allocations in `react_combustion`). It may matter if gameplay lets material leave a reserved canvas. | `results-001E.md` §7 |
| **Graphical RSS +4–10%** | Unattributed; headless native RSS is identical. Measure at matched tick counts. | `results-001D.md` §6 |
| **Deferred-event performance** | `react_blast --blasts N` exists. Cost is flat to 64 per tick; the default capacity is 1,024. | `results-001E.md` §6 |
| **Sparse or arena World storage** | A chunk is 128 KB of cells plus 32 KB of temperature, and every resident chunk pays it even when empty. | `results-001E.md` §2 |
| **Job scratch memory** | About 10 KB per `JobResult` slot, mostly discovery report arrays. The game's `4 × chunks` formula gives about 40 KB per chunk. | `results-001E.md` §9 |
| **Huge-World construction** | `reserve_region` costs about 37 µs per chunk, dominated by first-touch page commits. | `results-001E.md` §2 |
| **32768² (billion-cell) run** | Needs about 8.7 GB with `ENGINE_BENCH_CORES=8192 ENGINE_BENCH_TEMP=islands`. Run with at least 16 GB free and abort below 4 GB. | `interleaved_matrix.py` plan `giga` |
| **Workbench beyond 2048²** | Native cost now follows activity, not area; the graphical, upload and rendering paths are unmeasured. | `results-001E.md` §5 |
| **Chemical and thermal workloads** | Neutral under every candidate; combustion has a possible 2–4% at 12 workers. Fire and Wood strength is a material-law matter, not performance. | `matrices/mx-001e-reactive.jsonl`, `ab-001e-combustion12.txt` |

## 9. Reproduction

- **Building:** apply the manifest's patches to `git archive 2e8d81dd9` and build with
  `tools/perf_engine/build_bench.sh`.
- **Exactness:** `tools/perf_engine/wave_oracle.py <main> <candidate> --verify <verify>
  --set all`.
- **Timing:** `tools/perf_engine/interleaved_matrix.py --plan
  actors|giga|density|pf|reactive|deferred|small`, summarised with `matrix_summary.py`.
- **CI-equivalent suites:** `tools/perf_engine/family_suites.sh`.
- **Lifecycle and L1 probes:** `lifecycle_probe.cpp` and `poll_cpu_probe.cpp`.
