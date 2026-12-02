# Final 421 Windows mode evidence — independent archival replay

Application `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`.

**Disposition: REPAIR / HOLD.** Five of the 24 primary enabled arms in the three completed additional-mode campaigns exceed their unchanged observer budgets. Laboratory also retains adverse native-throughput results, and ordinary Workbench tails worsen consistently in several modes. This report does not contain final Windows Compact or Blueprint results; their original producer was still running when this report closed.

## Evidence and scope

The original measurements belong to [application run 46286482159](https://github.com/techrote/cybersand/actions/runs/46286482159). The local execution environment became unavailable before the three Windows mode ZIPs could be replayed locally. A separately reviewed, read-only [relay run 46292017910](https://github.com/techrote/cybersand/actions/runs/46292017910) authenticated their GitHub metadata, exact outer ZIP digests and sizes, safe extraction, original receipt hashes and source continuity. It loaded the numerical readers from a separate checkout of the exact application commit. It did not execute Godot, a benchmark, a new observation window or an application mutation.

The relay checked all 560 registered application inputs against exact committed Git bytes, plus 119 native/Rapier source inputs, native provenance manifests, committed LFS identities and recorded pinned engine identities. It did not freshly download or execute the engine/native binaries. That distinction remains explicit.

Specialist B independently reconstructed 153 original arrays and recomputed all 51 mode arms' frame percentiles, native rates and observer means in JavaScript, then recomputed all four-pair medians, actual min/max ranges and exhaustive descriptive bootstrap intervals. There were no discrepancies. Specialist A separately validated all 153 canonical array hashes from the original numeric token spans and independently reconstructed the Micro cohort. Specialist C and the principal agent independently hashed the complete decoded relay log.

The decoded log contains 793,556 characters / 793,599 UTF-8 bytes; its SHA256 is `20aae6f4e7912a623101d9556692de222f122e37e961061ba842b0d816bc3219`. This hashes the connector-decoded complete log, not GitHub's zipped-log representation. The preserved relay evidence artifact is `15322641144`.

## Observer and paired results

Each row contains four balanced Off/On pairs. Observer values are the **range across the four enabled arms**, in elapsed wall milliseconds per callback. The 5% frame-median and native-throughput targets remain unchanged. The bracketed paired values below are the **actual per-pair min/max range**; the full report also retains the separately computed descriptive bootstrap intervals. Four pairs do not establish statistical equivalence.

| Mode / workload | Observer range / budget, ms | Paired frame p50 median [range], % | Native loss median [range], % | Outcome |
| --- | ---: | ---: | ---: | --- |
| expanded / ordinary | 0.34266–0.68234 / 0.50 | -0.71 [-4.08, +0.64] | +2.17 [+1.88, +3.98] | Observer FAIL |
| expanded / actors | 0.46647–0.55135 / 0.50 | +1.88 [-0.12, +7.33] | -2.66 [-13.49, +2.97] | Observer FAIL; frame p50 inconclusive |
| micro / ordinary | 0.07752–0.08763 / 0.10 | -0.34 [-0.95, +0.00] | -0.61 [-3.18, +0.80] | Observer within budget |
| micro / actors | 0.08663–4.73237 / 0.10 | +0.12 [-0.64, +1.02] | -0.71 [-3.27, +3.00] | Observer FAIL |
| laboratory / ordinary | 0.36540–0.38034 / 0.75 | -0.29 [-0.53, +1.44] | +3.74 [+3.38, +5.02] | Observer within budget; native loss inconclusive |
| laboratory / actors | 0.48431–0.54507 / 0.75 | -1.15 [-3.06, -0.24] | +9.18 [+3.99, +10.58] | Observer within budget; native loss inconclusive |

Micro fails the actor observer budget in pair 4. Expanded fails ordinary pair 4 and actor pairs 1, 2 and 4. Laboratory remains within its observer budget in all eight primary enabled arms, but its ordinary and actor native-throughput intervals cross 5%. The actor native-loss median is **9.18%**, with three of its four observed losses above 5%; the registered interval classification remains inconclusive.

Median frame intervals do not settle the responsiveness question. The retained tails are:

| Mode / workload | p95 effect range, % | p99 effect range, % | Largest frame interval, Off → On, ms |
| --- | ---: | ---: | ---: |
| expanded / ordinary | +16.35 to +67.94 | +0.04 to +8.80 | 293.012 → 293.290 |
| expanded / actors | -39.03 to +22.48 | -20.96 to +27.47 | 404.112 → 408.482 |
| micro / ordinary | -0.96 to +70.33 | +1.48 to +75.95 | 201.654 → 218.767 |
| micro / actors | -5.56 to +61.13 | +1.74 to +25.13 | 333.180 → 498.335 |
| laboratory / ordinary | +7.77 to +64.47 | +0.22 to +9.21 | 278.528 → 392.839 |
| laboratory / actors | -22.19 to -1.60 | -23.89 to +0.69 | 404.770 → 413.929 |

Expanded ordinary and Laboratory ordinary have adverse p95 and p99 effects in every pair. Micro p99 worsens in every ordinary pair and every actor pair. These observations remain adverse even where median and throughput sample targets are within their limits. The largest-frame comparison combines each workload's four arms; it is not itself a paired effect estimate.

## The retained Micro draw-region failure

The graphless Micro actor pair 4 contains **330,430 µs of cumulative draw-region elapsed time across 11 submissions**, with 71 callbacks in a 12.270154-second window. Processing contributes another 5,568 µs, including 3,340 µs of sampling and 1,540 µs of presentation preparation. The complete observer mean is **4.732366197 ms per callback**; the largest recorded frame interval is **498.335 ms**.

The other three Micro actor arms contain only 710–781 µs of cumulative draw-region time. This acceptance arm has no per-draw/subregion records, so it does not prove a single 330 ms event, locate a particular text call or establish a font, rendering, operating-system scheduling or GPU cause. Micro contains no chart geometry, which establishes that expensive draw-region observations are not confined to graph-bearing modes.

Expanded ordinary pair 4 is a separate adverse observation: processing averages 490.17 µs per callback, including 368.69 µs of presentation preparation and 109.17 µs of sampling; draw submission adds 192.17 µs per callback. Its 0.682337349 ms observer mean exceeds the 0.50 ms budget. Sampling and presentation are nested inside processing and must not be added a second time.

These are elapsed wall regions, not measured OS CPU consumption. The actual adapter is Microsoft Basic Render Driver through ANGLE; no TITAN RTX or physical-display claim follows.

## Original failures and relay limitation

The original Windows breadth survey artifact `15320520902` still contains only the first `paused_small-pair1-off` attempt: one of twelve planned arms, zero valid numerical windows. It failed ordinary Workbench startup before workload installation, observer configuration or warmup. Its process exited 1, with `timed_out=false`; the whole-process duration does not establish the cause of the initial readiness failure. The separately registered single replication must remain a separate population, and was not executed by this relay.

The failed graphical cohort artifact `15321558902` was authenticated and its complete original file index checked. The relay exported nine passing case summaries before the next large summary exceeded the unchanged 128 KiB log-record bound. That is an **apparatus export refusal**, not the identity of the original application's failed case. A narrowly scoped graphical-only relay correction streams the original qualification JSON through already bounded chunks; the first relay and its refusal remain retained. No numerical observation is repeated by that correction.

Original mode artifacts: Expanded `15322001136` (SHA256 `aa9071d508cf83a9223bca11b39808650e8c4f6cf89435ef08de445b9794dc5e`); Micro `15321866899` (`9b35ccf54a7bb12511b61e81ca36f8e2b3597bb9885a83b46101855925618650`); Laboratory `15321622190` (`f6148021ce955d463a8628434527bdfdc79550554bb1704fb730fe050e1eee14`). Each contains all 17 original arms, including its separate cadence control.

Complete machine-readable B report: Git blob `60384f6477f6370dea039614ee2cd33b6ee359e8`. Compact closure: `2ea8a40665dc5c2b038a23168a91543f3e27a4d7`. Independent principal-agent decisive-arm review: `e9427740270a2051c858d583723f5fb9cd1ea9ed` (SHA256 `93915b57ad96ac35f4523bb9382c31eb24b16fccbd596dfa8776853cf1357094`). These are remote evidence records; this report makes no claim that a new local file was saved during the execution-environment outage.
