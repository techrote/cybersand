# Final-source Windows workload survey — registered attempt 2

## Disposition

The complete unchanged-source survey now has **12 valid arms across three workloads and two balanced pairs per workload**. All six enabled Compact observer-region means were below the unchanged **0.25 ms per callback** budget. These two-pair observations remain descriptive; they are not a replacement for the four-pair primary acceptance campaign.

Substantial adverse tails remain. Both 2048² pairs had p95 interval increases of **51.46% to 55.55%** and p99 increases of **6.50% to 8.20%**. Both continuous-publication pairs had p95 increases of **17.50% to 17.91%** and p99 increases of **54.64% to 78.25%**. The large-World native-throughput-loss interval still crosses 5%. A small median interval effect and a bounded observer region do not establish acceptable tail latency.

The original survey attempt stopped before workload setup, warmup or measurement. Its failed admission remains preserved as artifact 15320520902. This report covers only the prospectively authorized second survey population. No arms from the two attempts are pooled, and the successful later admission does not identify the first failure's cause. The application recommendation remains **REPAIR**, with the release **HOLD** pending owner acceptance and unresolved performance findings.

## Identity and method

The application is `421376abe3ce60b33368c9822f6b25c3d3765edd`, tree `4577e81c4f70967a423200d4f50436da92fb6b4d`. The original producer run is [46286482159](https://github.com/techrote/cybersand/actions/runs/46286482159), with actual repeated survey job 141445516070. The original second-attempt artifact is **15323824189**, 1,295,653 bytes, SHA256 `4d441a6ebcbe012d198cee4b37db9b4896734f289d4d62ebd7e6a07c3910383b`.

The one-repeat protocol was registered at 18:10:16 UTC on 2026-11-29 and dispatched once at 18:19:26 UTC. Its immutable registration is [windows-replication-registration.json](https://github.com/techrote/cybersand/blob/38a5e54aeb25095979da938da0b5e248a7cf1007/docs/audits/2026-11-29-wb-ergonomics-002/qualification/windows-replication-registration.json), SHA256 `d21ffc2d8bb6e43e48c7ae12e4f6dcec7753d31d0959131c5a8e389c7e2c68d2`. The same source, workload schedule, warmup, windows, budgets and pair count were retained. Successful Micro, Expanded, Laboratory and Linux campaigns were not repeated.

Each arm completed at least 60 seconds of warmup: the observed range was **60.000906–60.152006 seconds**. Its registered 12-second measurement window actually lasted **12.003257–12.101820 seconds**. Every enabled history held 96 actual observations at both boundaries. All six Off arms had **absolute zero and zero differences** for every retained observer-work counter, with empty histories.

The host identifies Godot `4.7.stable.official.5b4e0cb0f`, `opengl3_angle`, and **Microsoft Basic Render Driver through ANGLE/D3D11**, at 1280×800. These are hosted software-renderer observations. They are not measurements of the owner's physical Windows/NVIDIA system.

## Results and uncertainty

Observer numbers below are elapsed wall time for processing plus draw submission divided by actual measured callbacks. The retained machine field is named `observer_cpu_mean_ms_per_frame`; it does not measure CPU consumption or physical display frames. The percentage cells show **median [actual per-pair minimum, actual per-pair maximum]**. Positive interval effects and positive native-throughput losses are adverse.

| Workload | Observer range, ms/callback | p50 effect, % | Native loss, % | p95 effect, % | p99 effect, % |
|---|---:|---:|---:|---:|---:|
| paused_small | 0.090136–0.092563 | -1.22 [-2.17, -0.26] | N/A | -1.49 [-2.21, -0.76] | -1.90 [-2.40, -1.40] |
| large2048 | 0.140363–0.166194 | -1.05 [-1.37, -0.73] | -3.82 [-13.86, +6.22] | +53.51 [+51.46, +55.55] | +7.35 [+6.50, +8.20] |
| active_publication | 0.081490–0.084953 | +0.02 [-0.01, +0.05] | +0.02 [-0.01, +0.04] | +17.70 [+17.50, +17.91] | +66.44 [+54.64, +78.25] |

The observed largest individual callback intervals were **78.074 → 76.127 ms** for the paused control, **236.214 → 240.753 ms** for the 2048² World, and **131.883 → 148.777 ms** for continuous publication, comparing the largest Off and On interval across each workload's two pairs.

For completeness, the exhaustive paired two-of-two percentile bootstrap produces the following descriptive 95% intervals for the median effect. These endpoints differ from the raw pair ranges above; neither representation should be mislabeled as the other. Two pairs do not provide an equivalence claim or a robust population tail estimate.

| Workload | p50 bootstrap interval, % | Native-loss bootstrap interval, % | p95 bootstrap interval, % | p99 bootstrap interval, % |
|---|---:|---:|---:|---:|
| paused_small | [-2.101, -0.333] | N/A | [-2.157, -0.816] | [-2.364, -1.434] |
| large2048 | [-1.349, -0.752] | [-13.108, +5.471] | [+51.612, +55.400] | [+6.560, +8.137] |
| active_publication | [-0.003, +0.053] | [-0.004, +0.036] | [+17.514, +17.894] | [+55.521, +77.366] |

The paused and publication workloads fall within the sampled median diagnostic targets. The large-World native-loss bootstrap interval is **−13.108% to +5.471%**, so that target remains inconclusive. All three workloads retain `not_qualified_two_pair_descriptive_survey` as their acceptance status.

## Observer cost and achieved refresh rates

The Compact display schedule remains fixed at at most 1 Hz, while actual owner sampling retains the unchanged at most 5 Hz ceiling. The achieved rates below follow the available callbacks. Processing includes sampling and presentation; those subregions must not be added to processing a second time.

| Enabled arm | Callbacks/s | Samples/s | Displays/s | Processing µs/callback | Sampling µs/callback, nested | Presentation µs/callback, nested | Draw µs/callback |
|---|---:|---:|---:|---:|---:|---:|---:|
| paused_small-pair1-on | 14.052 | 4.656 | 0.998 | 69.160 | 32.627 | 27.562 | 20.976 |
| large2048-pair1-on | 8.428 | 4.132 | 0.909 | 105.098 | 48.510 | 46.902 | 35.265 |
| active_publication-pair1-on | 12.413 | 3.999 | 1.000 | 66.389 | 29.000 | 29.027 | 15.101 |
| paused_small-pair2-on | 13.845 | 4.560 | 0.995 | 70.868 | 33.479 | 28.407 | 21.695 |
| large2048-pair2-on | 8.140 | 4.070 | 0.914 | 124.755 | 56.541 | 57.898 | 41.439 |
| active_publication-pair2-on | 12.364 | 4.149 | 0.996 | 69.946 | 30.020 | 31.671 | 15.007 |

The 2048² observer means are 0.140363 and 0.166194 ms per callback in this population. That does not establish a causal cross-campaign improvement over an older source or erase the large tail increases in these same pairs. There is no per-draw trace in these acceptance-style arms, so their aggregate draw totals cannot identify a font, renderer, scheduler or GPU cause.

## Read-only replay and retained evidence

[Relay run 46296971545](https://github.com/techrote/cybersand/actions/runs/46296971545), job 141453054811, performed no engine execution or measurement. It authenticated the original ZIP, checked all 56 safe member paths and 1,993,684 expanded bytes, and replayed the exact application-committed numerical reader. It independently checked all 560 registered application inputs and 119 native-source inputs against Git, plus original runtime provenance, LFS identities and pinned engine identity. This replay did not freshly download or execute engine/native payloads.

The hosted relay's independent Python reduction and Specialist B's separate JavaScript reconstruction agree on all **12 arms and 36 original frame/history arrays**, quantiles, native rates, observer means and paired reductions. There were zero replay discrepancies. B also independently verified every one of the 36 canonical array SHA256 values directly from the original numeric-token spans, preserving Python float spelling and the canonical trailing newline. Exact original arrays and original float-token spellings remain in the retained original evidence and relay log; the companion report JSON preserves full numerical results, source bindings, individual arm regions and array digests. The relay's stored-summary comparison is scoped to the replayed arm metrics and workload fields, not an assertion that every unrelated summary field was re-executed.

Specialist C independently hashed the complete connector-decoded log as **385,677 UTF-8 bytes**, 385,675 characters and 79 records: SHA256 `1de9c207d79347ff7b5e6b683edce84e0b280d23112dfb83f239620dff33a2db`. This digest covers the exact decoded job log representation, not GitHub's original zipped log bytes.

The retained relay artifact is **15323683619**, 2,629,183 bytes, SHA256 `0bc66515b2cb6ae2a9f8ec9de6105bd5c67861deba4220ede9fffb92f56f7696`. Original campaign registration SHA256 is `3ba7d8c9863ff8e5962095f4f255e41a75eef5fc15dc1a0dffbda29e9b41b506`; original summary SHA256 is `219e5fce016841f591d8fd0225ce4c1fc91aef8b16d942c2004fb63f79d5a72c`. The read-only relay summary SHA256 is `804f26eeae91efab6135e9b799a2725eed46ad91f3ee521f5eadffa2a5e2ce7c`.

The original failed attempt remains separately bound to artifact **15320520902**, SHA256 `24a8b4536ab6741cdd5f34158e8856533caa11c5752e571bd9fc3f0ef19e52cc`: one recorded startup arm, zero valid windows, exit 1, no outer timeout. Its 105.453-second whole-process duration does not establish which readiness condition failed or why. No threshold, timeout, source or observation frequency changed for this replication.
