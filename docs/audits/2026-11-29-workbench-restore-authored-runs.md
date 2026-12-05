# Ordinary Workbench performance: Restore authored-run memo

> Converged onto `perf/workbench-native-admission-phases` (PR #800) as `f870626a8`,
> `d2ab0dc56` and `dca5189e3`; the combined measurements are in
> [native admission phases](2026-11-29-workbench-native-admission-phases.md).

Dated engineering evidence, 29 November 2026. It records one localized
user-visible delay, one narrow change and its matched physical repeat. It grants
no mainline promotion, physical owner acceptance or default change beyond the
committed code. Earlier adverse runs are retained unchanged.

## Starting point and measured identities

| Item | Identity |
|---|---|
| Starting source | merged `ac17b84c269614e161a387eca255b3d8d199de12`, tree `3148aa4c04de81dfc383781abdcf7bedbf22e0ac` (identical tree to qualified candidate `a57e0c6cf`) |
| Change | branch `perf/workbench-restore-authored-runs-cache`: `3f86559c0` (memo) and `bb555b479` (Main-thread-only memo), tree `a1db613e6ba1a5fae56995d2d31933b3c2d62bdd` |
| Engine | official Godot 4.7 stable, SHA-256 `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Native | `cybersand_native.windows.x86_64.dll` `0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8`, build `b7c79f07`, from run 46132881112 artifact 15258800849 |
| Rapier | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |
| `scripts/main.gd` | `32281d50ed7e…` in every local arm (unchanged by this work) |
| Witness | `tools/pubpres_mainline/run_spawn.py`, observer `47c394da…`, owner start `891f1309…` |

## Original three-case Windows measurement (run 46208441928)

The sealed request on `codex/pubpres-measurement` (`e3e5c0b24`) measured
`wave_512_follow`, `wave_1024_follow_4` and `wave_gameplay_2048_follow` in
M/P/C/C/P/M order on hosted Windows Server 2022, AMD EPYC 7763 (4 logical),
Microsoft Basic Render Driver ANGLE. Sources: M `50e3bcb8` (native `e0a15be0`),
P `9f212725` (native `619818a8`), C `a57e0c6c` (native `0fa95cd8`); engine
`b2ca888d`. Artifact 15290235480 (`sha256:66343fac…`) retains every arm folder,
receipt, trace and the rejected arm's project.

| Workload | Six arms | Fifteen first-144 body/input pairs | Matching sampling clocks (M hook; P source) |
|---|---|---|---|
| wave_512_follow | yes | 15/15 equal | yes; M/C/C/M SUPPORTED, P/C/C/P NOT_ESTABLISHED |
| wave_1024_follow_4 | **no** (arm 2 C rejected) | not evaluated by the original run | not evaluated |
| wave_gameplay_2048_follow | yes | 15/15 equal | yes; M/C/C/M SUPPORTED, P/C/C/P NOT_ESTABLISHED |

`freemass_2048_follow` ran separately (run 46206200786) and is not part of this cohort.

### Wave1024 capture endpoint

Arm 2 was rejected by `measurement_observer.adapt_trace`: "native completion
observation lies after the registered capture". The only such row is native
tick 120, body sample 205. Its origin is the sample published by the last
credited step 203 (callback 562 completed it at `65245787` µs and then waited
for sample 205). Native tick 120 ran for about 7.3 ms. It was observed 183 µs
after the registered end `65253080` µs, on the `existing_post_tick_result_capture_entry`
clock, with its result captured 262 µs after the end. No credited physical step
consumed it; the highest consumed tick is 119. All 203 genuine steps, the 11 input
segments and 203 exact consumed commands lie inside the capture.

A scratch replay applied the original reader unchanged, and the rejection
reproduced. It then withheld only that uncredited post-end observation from the
endpoint predicate, retaining it as right-censored, and changed nothing else.
The arm was then admitted, and Wave1024 formed a six-arm cohort with 15/15 equal
pairs and verified M-hook and P-source sampling points. M/C/C/M was
SUPPORTED_FOR_THIS_COHORT and P/C/C/P was NOT_ESTABLISHED. This is a replay, not
a substituted original result. The original failure remains the run's outcome,
and the reader is not changed here.

## Selected delay and localization

The hosted Mixed2048 patrol had five-minute frame gaps of p50 110, p95 168 and
maximum 279 ms at 15.9 steps/s. Those numbers are dominated by the software
renderer, so they were not selected. The hosted spawn pair (run 46206996960)
showed Mixed2048 scene replacement of about 4.3 s to first coherent draw, with
a 376 ms synchronous request.

On the physical owner machine (Windows 11, Ryzen 5 5600X, TITAN RTX via ANGLE
D3D11, Stock Safe, Full two-slot, `physical_owner`, all-worker completion, six
native workers requested), the baseline Mixed2048 recording-on stages were:

| Stage | Place cases (ms) | Restore (ms) |
|---|---:|---:|
| Request preparation (Main, synchronous) | 10–19 | **227** |
| Native admission: preparation to terrain packet (worker) | 629–727 | 642 |
| Terrain collider install (Main, 32 chunks/750 µs per frame) | 100–181 | 164 |
| Ready to adoption (worker commit and publication) | 123–163 | 139 |
| Adoption to first coherent draw | 19–33 | 20 |

The only draw gap over 100 ms in the whole Mixed2048 process was the Restore
frame, at 233.7 ms (recording off: 246.6 ms). The recorder places
214.7 ms between `authored_validation` and `actor_recipe_and_retained_motion`.
That interval is `Setup.rectangles` re-rasterizing and rescanning all 2048 rows
of the unchanged installed start (`godot/scripts/workbench_setup.gd`,
`compile_rectangles`).

## Change

`Setup.rectangles` keeps a one-entry memo of the last successful compilation,
keyed by exact extent and a private deep copy of the stamps (strict `Array ==`).
It returns fresh copies. Only the Main thread reads or replaces the memo; the
paint planner `Thread` compiles directly. The transient brush capacity probe in
`shared_workbench.gd` calls `compile_rectangles` directly. The native World,
worker ownership, publication, presentation, Water, RAMCACHE, Strata and
ObjectShard M4 code are untouched.

## Matched physical repeat (B-C-C-B)

Recording on/off are separate processes. Both scenes run all six production
cases in every process.

| Mixed2048 Restore | B1 | C1 | C2 | B2 |
|---|---:|---:|---:|---:|
| Request, on / off (ms) | 226.7 / 239.1 | 18.4 / 12.2 | 13.7 / 20.4 | 220.8 / 230.6 |
| Draw-gap max during case, on / off (ms) | 233.7 / 246.6 | 66.8 / 68.7 | 69.0 / 67.2 | 227.9 / 237.4 |
| Draw-gap p95, on (ms) | 19.5 | 19.0 | 18.2 | 19.3 |
| Owner admission = first coherent draw, on (ms) | 1190 | 877 | 893 | 1094 |
| First completed physical step, on (ms) | 1234 | 920 | 935 | 1139 |
| Physical gap max across the case, on (ms) | 1266 | 936 | 966 | 1172 |
| Input admission to physical application, on (ms) | 51.8 | 47.5 | 48.0 | 51.1 |
| Post-admission steps/s · native ticks/s · simulated s/s | 54.9 · 15.4 · 0.91 | 50.7 · 16.7 · 0.84 | 53.9 · 16.1 · 0.90 | 52.2 · 15.1 · 0.87 |
| Whole-process draw-gap max, all cases, on (ms) | 233.7 | 80.9 | 69.0 | 227.9 |
| Process CPU (s, mean cores) · peak RSS (MB), on | 131.0, 1.81 · 978 | 130.0, 1.73 · 1000 | 110.9, 1.65 · 918 | 119.0, 1.66 · 989 |

The B-C-C-B arms used `3f86559c0`. A later single confirmation at final
`bb555b479` passed all four processes. Mixed2048 Restore request was 19.3 / 15.6 ms
(on/off), with a draw-gap maximum of 68.3 / 71.4 ms. Admission was 924 / 911 ms
and the whole-process draw-gap maximum was 76.8 / 71.4 ms.

Wave512 Restore request fell from 23–33 ms to 8–11 ms. Its draw maxima stayed
under 40 ms. Other Place/Reset cases are unchanged within run-to-run spread.
Every arm passed the witness's identity, accepted-input, physical-application
and actual Rapier progression checks. Every recording-on arm reported a complete
recorder with no loss.

## Residuals and gaps

- Each Mixed2048 Place/Reset/Restore still halts physical progression for about
  0.9 s, against the 250 ms maximum objective. Native admission (about 620–770 ms,
  O(world area) on the worker) dominates. Source inspection attributes it to
  repeated whole-World `capture_native_facts`/`physical_state_hash` passes and
  per-cell construction. That attribution is not yet timed per phase. Terrain
  install at 32 chunks/750 µs adds 100–180 ms, and the worker commit turn adds
  120–160 ms. These remain unresolved.
- The memo removes the cost only when Restore resubmits the exact installed
  stamps. First installs, edited starts and paint-editor validation still compile.
- C1 overlapped three read-only review agents. Process CPU and peak RSS differ
  within the B arms' own spread, so no CPU or memory change is claimed.
- The spawn witness records draw callbacks, not scanout. It does not record
  per-draw material/actor age or first visible response; those are not reported.
- Hosted results remain software-renderer observations. Local runs are physical
  Windows 11 / Ryzen 5 5600X / TITAN RTX observations of bounded witnesses, not
  five-minute owner acceptance.

Regression results, all on the final source with 0 failures:
`test_workbench_rectangles_memo` (11 checks), `test_paint_editor_history` (1884),
`test_workbench_actor_sandbox` (536), `test_workbench_actor_catalog` (415) and
`test_workbench_canvas` (140).
