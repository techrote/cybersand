# Hosted browser performance analysis

**Application source:** 7aa12f4393c093304c96c2404069780439c3de67.  
**Disposition:** cloud research / Draft-HOLD. No browser or worker default is promoted by these measurements.

The browser runs establish three distinct cost regimes. Empty 512 worlds are substantially constrained by presentation and callback delivery despite tiny native ticks. Ordinary Wave512 adds substantial native cost, especially in the hosted Firefox runtime. Eight actual Rapier bodies add much more native/owner work than measured Rapier step time, and part of that native activity remains after every retained body observation reports sleep. A same-host worker sweep demonstrates useful native scaling from one to four workers, while Chromium's delivered reference throughput can remain almost unchanged.

The original application reports are retained in [main run 46559615117](https://github.com/techrote/cybersand/actions/runs/46559615117); private reference and pacing reports are in [follow-up run 46562598488](https://github.com/techrote/cybersand/actions/runs/46562598488). [hosted-browser-summary.json](hosted-browser-summary.json) projects their exact distributions, source and artifact hashes, lifetime-guarded rates, actor observations and other evidence. [browser-receipts/summarize.py](browser-receipts/summarize.py) recreates that projection without executing a workload. Original receipt hashes bind every result; a field omitted from a console excerpt is not treated as unavailable in the original.

## Scope and clocks

All four main jobs completed. They use separate cloud hosts, so **compatibility versus threaded rows are not a controlled worker-speed comparison**. Chromium 141.0.7390.37 uses headless SwiftShader; Firefox 142.0.1 uses headless cloud Windows software ANGLE. This is neither physical owner Firefox nor TITAN RTX evidence.

| Main job | Cloud host | Actual native capacity |
|---|---|---:|
| Chromium compatibility | Linux 7.0.0-1020-azure; AMD EPYC 7763; four logical CPUs | 1 |
| Chromium threaded | Linux 7.0.0-1018-aws; Intel Xeon 6975P-C; four logical CPUs | 4 |
| Firefox compatibility | Windows 10.0.26100 / hosted windows-2025; AMD EPYC 7763; four logical CPUs | 1 |
| Firefox threaded | Windows 10.0.26100 / hosted windows-2025; Intel Xeon Platinum 8370C; four logical CPUs | 4 |

The ordinary application uses its existing 60 Hz fixed quantum and Responsive catch-up limit of two. The probe distinguishes completed native ticks, actual actor physics steps, engine physics callbacks, process callbacks, engine drawn-frame counts and browser RAF opportunities. Engine physics callbacks can continue while paused; they do not imply semantic progress. No-body scenes expose no actor owner, so their actor-step rate is unavailable. Actor-step rates in eight-body windows require unchanged actor session and epoch independently of the native World generation.

Application rates use copied counter deltas over their own observation-uptime interval. RAF and timer distributions use the independent browser window. The current reports show equal process and engine-drawn counts, but these remain separate counters; neither establishes GPU completion or physical scanout. With a configured 60 Hz quantum, 10 completed native ticks/s represents one sixth of the nominal native schedule. No independent physical game-clock or display fence was measured.

Phase distributions sample the last completed phase at nominal 500 ms intervals. They retain median, p95, p99 and maximum, but are not exhaustive per-tick distributions. Values can overlap and have different ages; native, owner, process, observer and upload medians cannot be added or subtracted as a disjoint CPU budget. The summary uses the name process_elapsed_ms. The inherited pacing report's process_cpu_ms field actually contains elapsed wall time and is explicitly renamed in this projection.

## Empty-world viewport experiment

The same ordinary 512 World is observed at actual canvas/CSS sizes 1280×800, 640×400, 640×400 and 1280×800, DPR 1. This ABBA order is preserved below. Each window requests eight seconds. Paused windows require unchanged native tick and simulation revision. Running windows keep the World while its state evolves; they are not equal-tick saved-state trials.

| Profile | Paused process callbacks/s, ABBA | Running native ticks/s, ABBA | Running process callbacks/s, ABBA |
|---|---|---|---|
| Chromium compatibility | 2.60 / 9.18 / 10.63 / 3.80 | 6.08 / 18.77 / 21.30 / 7.59 | 3.04 / 9.44 / 10.77 / 3.79 |
| Chromium threaded | 5.30 / 15.71 / 18.33 / 6.38 | 11.20 / 33.77 / 37.41 / 11.82 | 5.60 / 17.01 / 18.70 / 5.91 |
| Firefox compatibility | 21.28 / 47.49 / 46.76 / 21.34 | 40.69 / 54.88 / 54.32 / 36.78 | 20.64 / 44.05 / 44.51 / 18.77 |
| Firefox threaded | 18.48 / 40.90 / 40.03 / 18.63 | 35.18 / 53.18 / 53.07 / 34.86 | 17.65 / 36.39 / 37.09 / 17.56 |

The small/large ratio of the two paused-arm mean callback rates is 3.10 in Chromium compatibility, 2.92 in Chromium threaded, 2.21 in Firefox compatibility and 2.18 in Firefox threaded. Firefox's large arms are close to each other. Chromium compatibility's large arms drift from 2.60 to 3.80 callbacks/s, so its ratio is directional evidence rather than a precise repeatable gain.

Running native tick medians are approximately 0.025–0.035 ms in both Chromium jobs, 0.06–0.08 ms in Firefox compatibility and 0.10 ms in Firefox threaded. They cannot explain callback intervals of tens or hundreds of milliseconds. Pixel area changes callback delivery even with zero native progress. That directly establishes a substantial non-native bottleneck in these software-rendered environments. The viewport changes presentation area and UI layout; this control alone does not separate shaders, composition, UI draw and browser scheduling.

The empty world's upload serial stays at two. A retained upload_last_ms is a historical completed upload, not evidence of a fresh full upload every frame. The independent renderer/upload lane provides additional controls; its different scenes and execution boundaries prevent subtracting those costs directly from these application timings.

## Ordinary Wave512

The runner imports an ordinary Setup-v2 start through the file chooser, then uses Water Lab's actual **Wave Flow · default** and **Apply solver / tuning** controls. Native acknowledgement establishes the new generation, a healthy enabled solver and exactly 64,266 Water cells before ticks begin. Accepted parameters and fixture bytes remain in the original reports and summary.

Browser boundaries and the obstacle use authorable material 58, ReinforcedConcrete. The native corpus uses legacy material 1, Wall. Reservoir geometry matches, but these are not identical initial native states; browser and standalone rates cannot be combined as equal semantic work.

| Profile | Native ticks/s, ABBA | Process/drawn frames/s, ABBA | Native tick median ms, ABBA | Upload admission median ms, ABBA |
|---|---|---|---|---|
| Chromium compatibility | 5.82 / 16.84 / 18.94 / 7.27 | 2.91 / 8.42 / 9.47 / 3.63 | 16.89 / 17.83 / 18.20 / 17.92 | 0.535 / 0.615 / 0.620 / 0.555 |
| Chromium threaded | 10.02 / 26.60 / 28.13 / 11.46 | 5.01 / 13.30 / 14.06 / 5.73 | 12.95 / 12.42 / 14.64 / 13.16 | 0.574 / 0.636 / 0.651 / 0.616 |
| Firefox compatibility | 10.26 / 10.89 / 10.82 / 9.79 | 5.13 / 5.44 / 5.41 / 4.90 | 62.78 / 64.24 / 65.06 / 65.48 | 2.46 / 2.72 / 2.74 / 2.70 |
| Firefox threaded | 11.10 / 13.01 / 13.11 / 10.86 | 5.55 / 6.51 / 6.55 / 5.43 | 50.86 / 49.60 / 50.02 / 48.86 | 3.00 / 3.181 / 3.20 / 3.20 |

Every window records advancing Wave rounds and upload serials. Endpoints remain healthy with zero capacity refusals, seven or eight active chunks out of 36, and Water quantity "16387830". This is a bounded conservation/health witness, not full dynamic-state equivalence. Wave's two substeps and its round counter remain distinct from native tick count.

Firefox's native/owner cost dominates more strongly here: compatibility owner-turn medians are 68–71 ms alongside native medians of 63–65 ms. The small/large native-rate ratio is only 1.08 on that host and 1.19 on the separate threaded host. Chromium's corresponding ratios are 2.73 and 2.55. These observations support different causal priorities within the measured runtime/host combinations; they are not a general browser ranking.

Upload timings are CPU-side admission on the actual application path, without a GPU completion fence. Native update, staging, upload and rendering remain separately scoped. This comparison does not qualify a dirty-region strategy or a newly changed presentation cadence.

## Real Rapier bodies and natural sleep

The actor scenario imports three ordinary 512 authored starts with the same hard floor/walls and copied policy envelope: zero bodies, eight separated falling passive barrels, and eight near-floor barrels. It uses the normal actor owner and existing Rapier architecture. It never forces sleep, wakes a body or changes contact monitoring.

The observed solver is enabled, healthy Wave Flow with two substeps and zero
stored Water cells/quantity in these actor windows. The same floor/walls use
material 58, and the copied liquid policy is retained verbatim in each recipe.
In the sleeping windows, two of 36 Wave chunks remain active and 8–16 chunks are
solved by eight tasks at the recorded endpoints. This is actual zero-Water
Wave/body activity, not a zero-work native World. It motivates investigation of
dry Wave work without establishing that one particular phase explains all cost.

All four profiles observe awake bodies with reported contacts. All four subsequently satisfy the natural-sleep gate with two distinct observations of all eight sleeping bodies. In each later sleeping window, **every retained copied body observation also reports all eight asleep**. This proves retained observations, not unobserved state between nominal 500 ms samples. The contact window is accurately labelled *contact-to-settling*: each run contains awake-contact and sleeping observations.

| Profile | Native tick medians ms: zero / falling / contact-to-settling / sleeping | Rapier step medians ms: zero / falling / contact-to-settling / sleeping | Native and actual actor steps/s when sleeping |
|---|---|---|---:|
| Chromium compatibility | 2.845 / 22.03 / 19.485 / 10.55 | 0 / 0.12 / 0.25 / 0.05 | 5.955 |
| Chromium threaded | 1.525 / 17.235 / 13.79 / 8.575 | 0 / 0.091 / 0.065 / 0.054 | 10.398 |
| Firefox compatibility | 0.06 / 68.22 / 63.66 / 35.08 | 0 / 0.32 / 0.22 / 0.18 | 10.548 |
| Firefox threaded | 0.12 / 50.36 / 49.74 / 24.00 | 0 / 0.281 / 0.22 / 0.16 | 12.453 |

Actual actor-step and native-tick rates agree in these eight-body windows. The independent process rate is approximately half those values. Falling native rates are 5.918 / 10.126 / 7.417 / 9.011 ticks/s in the table's profile order. The sleeping windows retain 11 / 13 / 15 / 14 unique all-sleeping observations respectively.

Native active_blocks stays at four at both endpoints of every sleeping window. Native tick cost remains 8.6–35.1 ms while measured Rapier step cost is only 0.05–0.18 ms. The solver step alone therefore does not explain this workload's cost. The residual points to native/owner coupling and continuing work; the adjacent native instrumentation is needed to distinguish body masks, material phases and other contributions. The recorded scanned_cells=0 does not mean zero native work because that counter does not cover every phase.

The sleep wait starts after the eight-second contact window. Its roughly 0.62–0.99 second waits are not total spawn-to-sleep times. Reported contact points are capped existing direct-state reports, can include duplicate pairs and are not a complete solver contact census. These are evolving wall-time scenes, not fixed-state equal-work actor benchmarks.

## Worker count and yielding

The follow-up runs a separate private native Sand/Water reference in the launcher. Fresh 480 and 960 worlds execute ten warmup ticks and 120 measured ticks with deterministic replenishment. Terminal authored-level hashes match across actual worker counts for each side. Native timing excludes terminal export/hash; delivered rate includes one awaited process frame per reference tick and copied statistics. This is a native-versus-delivery control, not ordinary gameplay or Wave512.

| Browser / side | Actual workers 1: native p50 ms / delivered ticks/s | Actual workers 2 | Actual workers 4 |
|---|---|---|---|
| Firefox / 480 | 105.44 / 8.46 | 76.64 / 11.33 | 58.16 / 14.48 |
| Firefox / 960 | 405.84 / 2.36 | 264.98 / 3.51 | 188.52 / 4.90 |
| Chromium / 480 | 36.42 / 7.46 | 26.92 / 8.76 | 26.72 / 8.79 |
| Chromium / 960 | 98.43 / 7.24 | 74.85 / 6.96 | 64.58 / 7.25 |

Firefox's 960 median native tick falls about 53.5% from one to four workers; Chromium's falls about 34.4%. Chromium's delivered 960 rate is effectively unchanged despite faster native work. The required per-frame yield and browser/renderer delivery explain why faster native work need not increase semantic wall throughput. No phase subtraction claims an exact amount of pure waiting.

Requested counts are 1, 2, 4, 6 and Auto in fixed order. Both hosts clamp six and Auto to four actual workers. The repeated actual-four rows are stable, but they do not measure six-worker contention or establish an optimum beyond four. Fixed ordering leaves host drift as a limitation. Global process worker preference is unchanged, configured capacities agree with readbacks, and complete per-tick samples remain in the originals.

Distinct task claimants and parallel dispatches do not establish concurrent CPU execution, utilization or worker idle time. Browser PThread running/unused/registered arrays likewise describe ownership metadata. Native dispatch/task/wait spans in the separate opt-in instrumentation retain their own source and workload scope.

The reference yields between atomic ticks. Firefox's one-worker 960 row has a measured maximum native tick of 447.3 ms. Browser responsiveness cannot be bounded below an already-running atomic tick without a different owner contract. This mission does not split a tick or change simulation laws to manufacture a smaller delay.

### Compatibility reference failure and concrete fix

Firefox compatibility fails at progress sequence zero with no completed row; the observer waits 180 seconds and times out. This is not a low-throughput sample. Ordinary compatibility app, actor and Wave measurements above completed independently.

The exact compatibility-only expression assigns an untyped ternary branch [1] to Array[int]. Pinned Godot 4.7 reproduces an Array-to-Array[int] assignment error before the first progress callback. Initialising the typed list to [1] and conditionally assigning the duplicated threaded list passes both branches. [The triage receipt](browser-receipts/compat-reference-typed-array.json) retains the exact failing/corrected microcases, output, source hashes and pinned binary hash.

The hosted report itself did not capture the GDScript exception. Local exact-branch reproduction and the matching execution boundary support the diagnosis; it is not described as a browser-captured exception. The repaired whole-source compatibility browser gate remains separate.

## Existing pacing choices

The owner-provided comparison imports the identical original authored start before each 2 / 1 / 8 catch-up setting, preserves the configured 60 Hz quantum and restores the original setting. Private reference Worlds retire before this ordinary Workbench episode.

| Browser | Maximum catch-up steps | Native ticks/s | Process callbacks/s | Play / Pause observer acknowledgment upper bound, seconds |
|---|---:|---:|---:|---:|
| Firefox | 2 | 24.84 | 12.42 | 1.14 / 1.23 |
| Firefox | 1 | 12.99 | 12.99 | 1.16 / 1.24 |
| Firefox | 8 | 59.57 | 10.93 | 1.06 / 1.65 |
| Chromium | 2 | 3.88 | 1.94 | 7.14 / 6.68 |
| Chromium | 1 | 1.92 | 1.92 | 5.06 / 6.59 |
| Chromium | 8 | 15.43 | 1.93 | 5.61 / 6.65 |

This demonstrates the interaction between callback opportunities and semantic catch-up. Chromium's nearly unchanged callback rate accommodates proportionally more native ticks as the burst limit rises. Firefox approaches its nominal native rate with eight steps while process/drawn delivery remains much lower.

Order is fixed and each wall window completes different semantic work. Last-tick samples therefore reach different evolving/settled states; larger sampled native cost in the one-step case does not establish a slower primitive. Acknowledgment includes UI action and subsampled observation, not physical input latency. These tradeoffs do not justify automatically selecting eight steps or changing the integration owner's policy.

## Input latency and scheduling tails

A separate input episode arms a pause-state witness, dispatches the ordinary trusted Play/Pause pointer event, observes the copied pause state and waits two later RAF callbacks. It ends paused, outside throughput windows. Event timestamp-to-listener and listener-to-witness-plus-two-RAF are separate:

| Profile | Empty event-to-listener ms | Empty listener-to-witness + 2 RAF ms | Wave event-to-listener ms | Wave listener-to-witness + 2 RAF ms |
|---|---:|---:|---:|---:|
| Chromium compatibility | 361.35 | 1315.66 | 329.24 | 1336.06 |
| Chromium threaded | 185.17 | 525.91 | 195.16 | 562.32 |
| Firefox compatibility | 106.38 | 615.60 | 162.36 | 238.06 |
| Firefox threaded | 28.80 | 326.98 | 196.72 | 653.66 |

Every witness is observed. These are one episode per report, not latency distributions. The proxy includes nominal 500 ms observation cadence, browser scheduling and two callback opportunities, without a GPU/scanout fence. Firefox compatibility's lower Wave proxy than empty proxy illustrates sample-phase sensitivity, not proof that adding Water improves interaction.

The following values describe the **first large-viewport running window only**. They preserve a defined condition rather than combining percentiles from different windows. All windows' distributions remain in the summary and originals.

| Profile / workload | Timer lateness p95 / p99 / max ms | RAF interval p95 / p99 / max ms | Long Task duration p95 / p99 / max ms |
|---|---|---|---|
| Chromium compatibility / empty | 642.85 / 644.20 / 644.20 | 349.99 / 349.99 / 349.99 | 340 / 346 / 346 |
| Chromium compatibility / Wave | 672.87 / 681.83 / 681.83 | 366.66 / 366.66 / 366.66 | 366 / 369 / 369 |
| Chromium threaded / empty | 361.96 / 364.57 / 364.57 | 199.99 / 200.00 / 200.00 | 199 / 205 / 205 |
| Chromium threaded / Wave | 403.26 / 524.61 / 524.61 | 233.33 / 349.99 / 349.99 | 220 / 344 / 344 |
| Firefox compatibility / empty | 112.58 / 130.32 / 130.34 | 94.02 / 113.12 / 114.72 | API unavailable |
| Firefox compatibility / Wave | 221.84 / 228.04 / 228.04 | 237.62 / 238.38 / 238.38 | API unavailable |
| Firefox threaded / empty | 124.68 / 137.78 / 142.60 | 97.78 / 130.98 / 133.10 | API unavailable |
| Firefox threaded / Wave | 202.64 / 209.10 / 209.10 | 227.40 / 242.68 / 242.68 | API unavailable |

Timer lateness measures delayed callback service, not pure idle time. Long Tasks API is unsupported in these Firefox runs; this is unavailable, not zero blocking. Chromium's long tasks and pixel-area sensitivity corroborate substantial main-thread/presentation pressure without attributing every task to native simulation.

## Observer overhead, cold work and memory

Four paused OFF / ON / ON / OFF windows measure the incremental scheduling probe. The application's test observer and control metadata remain enabled throughout. Mean ON/OFF callback-rate ratios are 0.9967 in Chromium compatibility, 1.0152 in Chromium threaded, 1.0637 in Firefox compatibility and 1.0177 in Firefox threaded. There is no consistent slowdown in these two windows per arm, but the small noisy sample does not prove zero overhead. Callback elapsed totals separately exclude delivery, polling and serialization perturbation.

The existing application observer is materially more expensive. Empty running-window sampled medians per nominal 500 ms are 13.0–14.4 ms in Chromium compatibility, 8.2–11.6 ms in Chromium threaded, 59.2–77.4 ms in Firefox compatibility and 59.5–60.8 ms in Firefox threaded. Read-only inspection, control collection, serialization and bridge publication endpoint costs remain in the evidence. The inherited geometry/property cache is predecessor work. The separate [provenance cache experiment](observer-provenance-experiment.md) targets one diagnostic API; its isolated improvement cannot be retroactively assigned to this unmodified application campaign.

| Profile | Empty: launcher / first World / 120-tick warmup, seconds | Wave: launcher / first World / 120-tick warmup, seconds |
|---|---|---|
| Chromium compatibility | 4.06 / 7.13 / 19.47 | 3.98 / 7.73 / 21.36 |
| Chromium threaded | 6.37 / 5.81 / 10.83 | 6.40 / 5.11 / 11.52 |
| Firefox compatibility | 14.05 / 19.62 / 3.02 | 13.60 / 19.69 / 13.52 |
| Firefox threaded | 21.15 / 19.32 / 4.18 | 21.55 / 19.37 / 12.02 |

Cold intervals are separate from warm throughput. Additional Wave import / solver-apply intervals are 8.62 / 5.36 seconds in Chromium compatibility, 4.86 / 2.83 in Chromium threaded, 2.05 / 1.98 in Firefox compatibility and 2.54 / 2.99 in Firefox threaded. These do not isolate compile, download, first-material or first-Rapier costs. Actor adoption separately records request-to-observed-first-progress, which includes UI and observer delay rather than isolating the first solver invocation.

Observed WASM linear capacity is 250,085,376 bytes in compatibility and 300,154,880 bytes in threaded application snapshots. These are allocated linear capacities, not live native use, browser-process RSS or proof of committed physical pages. No leak conclusion follows from capacity alone. Large-world replacement and upload memory behavior have separate source-bound receipts in the memory lane.

## Integration decisions and remaining limits

The tools distinguish semantic work, actual actor physics, process/draw counters, RAF, callback delay, CPU-side upload admission and subsampled native/host phases. Ordinary UI imports exercise Water and actors without changing simulation laws, body ownership or persistence. The typed-array repair enables the missing compatibility reference route. The diagnostic provenance cache has independent correctness/browser evidence and can be consumed separately.

No scheduling or worker default is selected here. Six-worker performance, GPU completion, physical input-to-photon and CPU occupancy remain unmeasured. Material-front and sparse/resting 1024/2048 envelopes belong to the common/native lanes. This browser campaign directly qualifies empty/Wave/actor 512 and private 480/960 references; it does not claim full ordinary 1024/2048 browser gameplay qualification.

These application receipts also lack an independent command-admission timer and
a complete disjoint Workbench-processing timer. Copied owner/process sections
and UI request-to-observer acknowledgment cannot substitute for those missing
boundaries. The detailed native phase instrument and renderer/upload controls
remain independently scoped evidence.

For owner evaluation, repeat sealed baseline/candidate app bytes on one machine/browser with the renderer recorded, use the same authored starts, preserve ABBA order and fixed-tick correctness witnesses, and report semantic progression separately from presentation. Cloud software-renderer evidence guides that evaluation; it does not replace it.

