# Final Windows Compact replication and separate Blueprint pilot

## Disposition

The sole prospectively registered unchanged-source Windows main-job replication completed its full **17-arm Compact campaign** and separate **two-arm Blueprint pilot**. Independent raw replay found no numerical or original-byte discrepancies.

**The repeated Compact campaign still requires repair.** Actor pair 4 measured **2.537165 ms per callback** in the observer's elapsed wall regions, above the unchanged 0.25 ms budget. The separate native-2 Hz cadence control measured **1.050050 ms per callback** and also retains a large cumulative draw cost. The control is not one of the eight paired enabled primary arms, so that additional negative observation is reported separately.

Ordinary p50 and both actor p50/native-throughput intervals cross their 5% targets. Ordinary p95 and p99 worsen in every pair; actor p99 also worsens in every pair. The Blueprint pilot has adverse p95 and p99 observations, with only one fixed-order pair.

This population does not replace the original attempt's four recurring actor observer-budget failures. There was no source change between the two populations, no pooling into an eight-pair acceptance sample and no selection of faster arms. The disposition remains **REPAIR / Draft / HOLD**.

## Identity, method and custody

Application: `421376abe3ce60b33368c9822f6b25c3d3765edd`; tree `4577e81c4f70967a423200d4f50436da92fb6b4d`. The original run is [46286482159](https://github.com/techrote/cybersand/actions/runs/46286482159), repeated producer job **141445515679**. Original artifact **15326105655** is 11,030,795 bytes, SHA256 `bb795f355f4ce956b91fbdc7c9d91b4bba9ca488fcc2591b8a53ee191da4b157`.

The finite replication protocol was sealed at 18:10:16 UTC on 2026-11-29, before original Compact result readback, and dispatched once at 18:19:26 UTC. It addressed missing functional and distribution coverage, retained the whole repeated numerical population, and did not remeasure the successful original extra-mode jobs. The [immutable registration](https://github.com/techrote/cybersand/blob/38a5e54aeb25095979da938da0b5e248a7cf1007/docs/audits/2026-11-29-wb-ergonomics-002/qualification/windows-replication-registration.json) has SHA256 `d21ffc2d8bb6e43e48c7ae12e4f6dcec7753d31d0959131c5a8e389c7e2c68d2`.

The original numerical population retains four balanced fresh-process Off/On pairs per workload, a separate cadence control, at least 60 seconds of warmup and the unchanged 12-second windows. Actual Compact warmup was **60.004084–60.135227 seconds** and measurement was **12.001947–12.131107 seconds**. Every enabled owner history held 96 actual observations at both boundaries. All eight primary Off arms had empty histories and absolute zero observer-work counters. The two Blueprint arms likewise kept Netgraph Off.

The host reports Godot `4.7.stable.official.5b4e0cb0f`, ANGLE/OpenGL compatibility and Microsoft Basic Render Driver, at 1280×800 with two requested native workers. These hosted software-renderer data do not establish physical Windows/NVIDIA behavior. Different achieved callback rates and costs across the unchanged-source cohorts must not be described as a new application speedup.

The principal authenticated and safely extracted all 200 original ZIP members. B then independently verified the original receipt/file chains and all **84 numerical-population files**, with identical hashes before and after analysis. B recalculated every stored per-arm metric, all paired effects and exhaustive bootstrap intervals from the original arrays and boundaries. The report retains **57 canonical frame/history-array digests**. Specialist A independently matched all 19 arms and paired reductions.

The unchanged read-only [hosted relay](https://github.com/techrote/cybersand/actions/runs/46300949580), job 141465487643, completed successfully using the exact committed numerical readers. Its decoded-log connector returned `Transport closed` without data in the root/B lanes. The recovered local checkout was unavailable, so B did **not** execute or claim a new local committed-reader replay. B's fresh work is an independent raw-data reduction of the authenticated originals. No engine, new measurement, source edit or original-evidence mutation occurred.

## Repeated Compact results

The observer column is the range of the four enabled arm means. Percentage cells contain **median [actual per-pair minimum, actual per-pair maximum]**. Positive interval overhead or native-throughput loss is adverse.

| Workload | Observer range, ms/callback | Primary observer failures | p50 effect, % | Native loss, % | p95 effect, % | p99 effect, % |
|---|---:|---:|---:|---:|---:|---:|
| ordinary | 0.101343–0.108881 | 0/4 | -8.10 [-10.69, +14.13] | +0.51 [-0.97, +1.73] | +56.52 [+49.98, +63.26] | +10.38 [+6.20, +54.13] |
| actors | 0.128188–2.537165 | 1/4 | +1.32 [-1.95, +8.37] | -3.26 [-25.03, +10.89] | +48.76 [-30.74, +57.45] | +29.53 [+2.31, +67.11] |

The exhaustive four-of-four descriptive median bootstrap intervals are:

- Ordinary p50: **−10.685861% to +14.127132%**, inconclusive. Native loss: **−0.969845% to +1.732089%**, within the sampled diagnostic target.
- Actor p50: **−1.947091% to +8.373819%**, inconclusive. Native loss: **−25.026060% to +10.888098%**, inconclusive.

Four pairs do not establish equivalence. The observed largest callback interval across ordinary Off/On arms was **168.496 → 181.483 ms**; for actors it was **361.003 → 384.470 ms**. Actor p95 effects were positive in three pairs and negative in one, while actor p99 effects were positive in all four.

The original attempt remains separate: ordinary observer means were 0.174872–0.194279 ms; all four actor means, 0.263500–0.297019 ms, exceeded budget through recurring processing and drawing cost. The repeated population has three actor means within budget and one much larger observation. Neither population cancels the other.

## Elapsed regions, actual rates and the separate cadence control

Processing includes sampling and presentation preparation. Do not add the nested sampling/presentation columns to processing again. These are elapsed wall regions, not operating-system CPU consumption or GPU timings.

| Repeated actor arm | Callbacks/s | Samples/s | Displays/s | Processing µs/callback | Sampling µs/callback, nested | Presentation µs/callback, nested | Draw µs/callback |
|---|---:|---:|---:|---:|---:|---:|---:|
| actors-pair1-on | 7.061 | 3.406 | 0.914 | 122.565 | 54.259 | 59.059 | 30.776 |
| actors-pair2-on | 7.928 | 3.716 | 0.991 | 105.510 | 43.802 | 52.948 | 22.677 |
| actors-pair3-on | 7.533 | 3.642 | 0.911 | 124.967 | 56.253 | 59.187 | 30.374 |
| actors-pair4-on | 7.523 | 3.803 | 0.992 | 121.747 | 51.813 | 60.956 | 2415.418 |

In actor pair 4, processing totaled **11,079 µs**, including **4,715 µs** of sampling and **5,547 µs** of presentation. Draw submission accumulated **219,803 µs across 12 submissions and 91 callbacks**. There is no per-draw trace in this arm. The aggregate does not prove one 219.8 ms stall or identify a font, canvas command, scheduler, driver or GPU cause.

The separate cadence control achieved **1.999676 native semantic ticks/s** against **13.414490 callbacks/s**, retaining the intended distinction. Its observer mean was **1.050050 ms/callback**: processing **10,808 µs** plus cumulative draw **158,250 µs**, over 161 callbacks and 12 submissions. Its largest measured callback interval was **229.405 ms**. This is an additional retained adverse observation, outside the paired primary-arm failure count and without per-draw localization.

The selected scheduled policies were unchanged: at most 5 Hz owner sampling and at most 1 Hz Compact display, with immediate explicit user operations handled separately. Actual actor sampling was 3.406–3.803/s, as constrained by available callback times; actual display was 0.911–0.992/s. No sample cadence was changed to obtain this result.

## Separate Blueprint pilot

Both Blueprint arms kept Netgraph Off. The fixed-order Off/On pair measured:

| Quantity | Off | Blueprint On | Effect |
|---|---:|---:|---:|
| Callback p50 | 94.408 ms | 95.928 ms | +1.610033% |
| Callback p95 | 97.4564 ms | 161.0254 ms | +65.228143% |
| Callback p99 | 150.9236 ms | 173.89764 ms | +15.222298% |
| Largest callback interval | 165.738 ms | 174.291 ms | Descriptive maxima |
| Completed native ticks/s | 59.335130 | 59.490757 | −0.262285% loss |

This supplies **one descriptive pair**, not replication, a confidence interval, an inferred general direction or target acceptance. The enabled Blueprint receipt reports visual guides with snapping false and no additional native Worlds or Play uploads. Its cumulative lifetime process/draw counters are not substituted for a measured-window observer budget.

The original first producer skipped Blueprint after its graphical failure. This pair is newly observed coverage in the registered replication; it is not a replacement for an earlier Windows Blueprint numerical result.

## History population correction and broader coverage limit

The registered history gate is **96 genuine owner observations**, verified at both boundaries. The raw callback ring has a separate **capacity of 512**. Capacity must not be confused with actual population or with the smaller timestamp-filtered percentile window.

The original and repeated Compact callback-ring populations are:

| Enabled arm | Original attempt: callback entries, start → end | Repeated attempt: callback entries, start → end |
|---|---:|---:|
| ordinary-pair1-on | 424 → 510 | 512 → 512 |
| actors-pair1-on | 272 → 325 | 429 → 512 |
| ordinary-pair2-on | 428 → 512 | 512 → 512 |
| actors-pair2-on | 268 → 322 | 466 → 512 |
| ordinary-pair3-on | 419 → 505 | 512 → 512 |
| actors-pair3-on | 273 → 327 | 452 → 512 |
| ordinary-pair4-on | 427 → 512 | 512 → 512 |
| actors-pair4-on | 275 → 329 | 458 → 512 |
| separated-native2hz-on | 512 → 512 | 512 → 512 |

All of these enabled arms retained **96 → 96 owner observations**, and all Off raw callback/owner histories stayed **0 → 0**. The original ordinary percentile windows contained roughly 70–73 retained intervals at the boundaries, and original actors 43–45; repeated ordinary windows contained 109–117 and actors 69–79. Those recent-window counts differ from the raw ring populations above.

The exact committed benchmark reader enforces `required_on_history_entries = 96` and its real timestamps, cadence, freshness and continuity. It does not require 512 callback entries at both boundaries. The stricter expectation in a later independent review helper caused a recorded helper refusal, not an original campaign failure or a reason to alter the registered gate.

The broader request for fully populated histories is **not completely covered for the callback ring**: original actor rings never reached 512 during their windows, and repeated actor rings reached capacity only by the end. The continuous full-capacity lifecycle protocol was not executed. No warmup, target, source or result was retrospectively changed, and no further measurement is inferred.

Existing extra-mode relay records retain cumulative `frame_observations` but omit exact `frame_history_size`. All 12 Micro/Expanded/Laboratory primary actor arms have cumulative counts below 512 at both boundaries, as do Expanded ordinary arms. These counts prove incomplete saturation there, but are not relabeled as exact ring populations. The companion JSON preserves the precise counter values and their limited scope.

## Retained identities

Compact registration SHA256: `9c7ec5c25424daf5d1b06fa994d90af5d5573ad83eff2e728289dcfa2d6cd706`; summary: `39163a5ca61a722766e8587e8a44f3b4e261ce1d005861eb18e625408603557e`.

Blueprint registration SHA256: `3f488ab601be3ad23e14e52fb0d35fc4586d8615dfc741e63a493f35f7ad5586`; summary: `2c341310ea7c63c65485ef725b71a6bb22a806403880551f8884ca50f0958896`.

Both original campaign records retain source-input digest `351a8f7a65f22246fe667e0ed80bbf4fe3c1c3f70840f8ae836787acc0f428a1` for 560 inputs and unchanged native/engine identities. The hosted relay carrier is artifact **15326460119**, 22,182,430 bytes, SHA256 `7462bbc70cd6e413bc9d1c9c20d60f8816980e17ea3c1002c86eb5b4ca93d373`.

Specialist A's independent raw review is blob `d4e34a99ad1c434a07b1c82858d320a3bc72c6f1`, SHA256 `e2934586333ea79aa916e271a7c0455947d7a514fcaa6a9b6bf55cc14374cc89`; its history addendum is `41f78385e5f0509104b954002715a1ec01922a2e`, SHA256 `07146f595d38d32b8e1b46a1ac0825d2590ec2fa3de2ab2351c9fb871d7f575b`. The principal's independent repeated arithmetic review has SHA256 `070e77df1330c648429822b69b1eeb85d6b42edebc00252eb9677e846b426002`. The companion B JSON retains all arm metrics, elapsed-region decompositions, paired values, original member digests, actual history populations and the precise verification scope.
