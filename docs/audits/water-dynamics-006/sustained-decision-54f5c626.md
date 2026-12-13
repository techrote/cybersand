---
title: Water Dynamics 006 — sustained comparison and profile decision
status: Planned
document-kind: evidence
scope: Frozen 54f5c626 native and graphical evidence, bounded candidate optimisation, no production admission
canonical-for: []
last-reviewed: 2026-12-05
related-documents: [README.md, campaign-47511385100.md, ../../operations/water-dynamics-evaluation.md]
---

# Sustained decision — 2026-12-05

Experimental / Draft / HOLD. Frozen source `54f5c6262127045820db8b59e403685b62487d77`, tree `e96584a529b63f262817a3e4c5c767041352e7e1`.
Original [short](https://github.com/techrote/cybersand/actions/runs/47527202396) 5/5, [sustained](https://github.com/techrote/cybersand/actions/runs/47527202357) 6/6, [application](https://github.com/techrote/cybersand/actions/runs/47527202385) 15/15, attempt 1. All eleven native ZIPs plus thirteen application evidence ZIPs and owner package ZIP (25 archives) independently downloaded and verified against original Actions SHA-256/ZIP CRCs. Raw register/CONFIG/RESULT/HYDRO/ticks reconciled; exact gas-off and profile configurations; all 374 executed processes, 198000 ticks, 1947 ledger checkpoints, 187/187 performance/behavior final hashes and 66/66 sustained repeat hashes agree. All 11 compact short one/four-worker hashes agree; all 11 gorge fine/ordinary hashes differ. No accounted Water loss or outer-boundary grid mass at any sampled native checkpoint. The larger geometry is a magnification, not a scale-invariant physics claim or an admitted Workbench extent.

## Native results

Each triple is source-region net drawdown %, median-of-repeat p50 ms, median-of-repeat p99 ms. Two counterbalanced repeats per group, gas off, four workers at original size and six for 2×, no warmup or host edits. Drawdown is not cumulative flux; centroid and dispersion include preexisting pools. Costs are full native World tick elapsed time, not CPU utilization or rendered FPS.

| Profile | Lip 512² / 4w / 600 | Gorge 2048×1024 / 4w / 600 | Canal 2048×1024 / 4w / 600 | Reservoir 2048×1024 / 4w / 1200 | Gorge 4096×2048 / 6w / 600 | Reservoir 4096×2048 / 6w / 600 |
|---|---:|---:|---:|---:|---:|---:|
| FreeMass | 10.352 / 3.953 / 5.027 | 0.181 / 4.406 / 6.566 | 0.192 / 11.805 / 47.501 | 1.755 / 9.671 / 11.249 | 0.000 / 5.453 / 11.146 | 0.132 / 18.434 / 22.496 |
| Standard PF | 42.732 / 6.707 / 8.943 | 9.563 / 15.326 / 21.393 | 13.988 / 138.748 / 147.939 | 10.736 / 78.965 / 106.210 | 3.555 / 34.755 / 52.361 | 16.635 / 312.178 / 385.627 |
| PF bulk | 69.706 / 8.042 / 9.627 | 30.483 / 22.428 / 34.903 | 11.084 / 82.386 / 87.753 | 18.432 / 57.928 / 65.217 | 15.303 / 65.797 / 79.000 | 9.576 / 152.904 / 242.524 |
| PF inertia 8 | 93.150 / 7.485 / 8.654 | 61.360 / 27.138 / 37.842 | 33.807 / 95.343 / 109.837 | 35.089 / 68.298 / 74.973 | 28.305 / 66.659 / 78.688 | 39.244 / 257.072 / 302.060 |
| PF high 16 | 92.977 / 7.252 / 8.533 | 65.499 / 26.235 / 35.517 | 33.950 / 96.241 / 109.116 | 34.338 / 67.287 / 73.498 | 32.565 / 64.265 / 79.697 | 38.977 / 255.620 / 300.654 |
| PF inertia 12 | 93.665 / 7.276 / 8.649 | 67.443 / 26.333 / 36.674 | 33.218 / 95.492 / 110.577 | 35.055 / 67.566 / 73.251 | 29.443 / 65.935 / 85.876 | 38.804 / 257.969 / 297.214 |
| Gameplay Wave | 29.962 / 4.848 / 5.346 | 8.781 / 13.062 / 20.599 | 1.646 / 26.192 / 34.839 | 4.189 / 19.013 / 29.364 | 1.232 / 14.756 / 52.225 | 0.761 / 27.972 / 128.909 |
| Fast Lip | 68.799 / 7.420 / 8.139 | 24.444 / 26.502 / 31.062 | 5.268 / 40.456 / 51.623 | 8.265 / 31.270 / 44.050 | 6.515 / 27.763 / 78.485 | 1.687 / 50.454 / 190.021 |
| Balanced Lip | 53.837 / 5.134 / 5.619 | 17.008 / 14.620 / 20.688 | 4.174 / 26.519 / 35.092 | 6.763 / 19.856 / 29.986 | 4.334 / 16.071 / 53.366 | 1.168 / 29.913 / 127.614 |
| Balanced 256 / large | 53.715 / 5.139 / 5.935 | 17.349 / 14.661 / 21.108 | 4.178 / 26.746 / 35.262 | 5.844 / 20.005 / 29.812 | 3.062 / 15.505 / 53.391 | 1.057 / 28.900 / 126.580 |
| Balanced 256 / small | 48.322 / 5.051 / 5.604 | 15.570 / 14.984 / 20.518 | 4.178 / 26.660 / 34.011 | 5.505 / 19.782 / 30.723 | 2.851 / 15.546 / 53.087 | 1.046 / 29.005 / 128.548 |

### Three-objective nondominated set

Maximise end drawdown; minimise p50 and p99. Every profile not listed is dominated on those **three specific** objectives, not necessarily visual quality, containment, chemistry, full app latency or parcel motion. Raw repeat timing differences are descriptive, not confidence intervals.

| Workload | Nondominated profiles |
|---|---|
| Lip 512² / 4w / 600 | FreeMass, PF high 16, PF inertia 12, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / small |
| Gorge 2048×1024 / 4w / 600 | FreeMass, PF bulk, PF high 16, PF inertia 12, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / large, Balanced 256 / small |
| Canal 2048×1024 / 4w / 600 | FreeMass, PF bulk, PF inertia 8, PF high 16, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / small |
| Reservoir 2048×1024 / 4w / 1200 | FreeMass, PF bulk, PF inertia 8, PF high 16, PF inertia 12, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / large, Balanced 256 / small |
| Gorge 4096×2048 / 6w / 600 | FreeMass, Standard PF, PF bulk, PF inertia 8, PF high 16, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / large, Balanced 256 / small |
| Reservoir 4096×2048 / 6w / 600 | FreeMass, PF bulk, PF inertia 8, PF high 16, PF inertia 12, Gameplay Wave, Fast Lip, Balanced Lip, Balanced 256 / large |

## Decision

- Balanced Lip improves sustained drawdown by 1.53–3.52× vs Gameplay Wave across all six groups, with 1.01–1.12× median native cost. p99 varies (e.g. gorge 20.688 vs 20.599 ms; canal 35.092 vs 34.839 ms). Retain existing experimental profile for interactive comparisons, not a default or owner-approved physical winner.
- Balanced 256 / large keeps near-equivalent drawdown in lip/canal/gorge but loses in reservoir and magnified gorge (3.062 vs 4.334%). No consistent median-cost win. Small pool further loses drawdown in several scenes and hits 4096; in canal, both 256 points share trajectory and peak sampled 1943 parcels. Do not replace the 512 reference or inflate capacity.
- PF inertia 12 wins sustained compact lip and ordinary gorge net drawdown, but 8 wins ordinary/magnified reservoirs and 16 wins magnified gorge and canal. The differences in nearly drained lip/canal endpoints are small; preserve all controls. No universal pour rate. At 4096×2048 reservoir, all inertia variants reach 32768 sampled parcels and 255–258 ms median; 12 and 16 also reach capacity in magnified gorge. No capacity increase.
- Gameplay/Balanced Wave remain useful for responsiveness; Fast Lip for stronger Wave discharge where the roughly 1.5–1.8× cost against Gameplay Wave is tolerable. PF bulk is cheaper than standard PF for dense canal/reservoir, but PF bulk drawdown is worse than standard PF on canal and magnified reservoir. Standard PF is the reference where reaction/gas semantics matter. FreeMass is low cost but weak discharge.
- Compact lip dispersion increases (cells) Gameplay 8.143, Balanced 14.090, Fast 16.934, PF inertia8 16.719, 12 15.071, 16 14.406. At ordinary gorge, dispersion decreases for all these; movement toward the shared basin is not equivalent to lateral spreading. Sampled parcel horizontal speeds reach up to 6 cells/tick for inertia and Fast Lip; Balanced varies by fixture, no claim of resolved grid velocity. No direct face flux or reflection measurement.
- Large-reservoir PF inertia head preparation about 41 ms of 255–258 ms median total (head metric is mean); the transport/remaining work is the largest opportunity, not gas (off in this campaign). Final-quarter median remains about 256–262 ms, so this is sustained cost, not just cold startup. Ordinary canal inertia final-quarter medians 94–96 ms. Do not present these as 60 Hz capable.

## Actual application and retained evaluator

Eleven Linux X11/llvmpipe scenes × eleven staged profiles, plus eleven extracted Windows ANGLE/Microsoft Basic Render Driver compact-lip runs: 132 graphical rows, original PNG SHA-256 and register/log hashes verified, every row advances at least 60 native ticks with healthy readback. Both original headless regression registers passed (gallery, 12-transition roundtrip, Wave spill, PF bulk). The app profile test checks construction and Wave options, not a separate PF family/gas readback for every row; native matched comparison is the authoritative gas-off configuration. Application test requests gas off. 121/132 graphical initial/final accounted quantities unchanged; all eleven river rows decrease by about 152k units (~0.24% of 62,875,350), including FreeMass. The vegetation scene is reactive, but the captured summary does not identify consumed causes. Preserve this as an interaction qualification gap, not an unexplained inert conservation failure or proven reaction equivalence.

Linux elapsed-per-native-tick includes running, UI/renderer/pacing and final capture overhead: canal Gameplay 90.75, Balanced 90.38, Fast 126.48, PF inertia8 229.27, PF high16 242.68 ms. These are not per-frame metrics. Windows compact extracted lane load 709–1190 ms, elapsed/tick 23.70–29.36 ms, final sampled native tick 6.526–13.860 ms. No hosted value is the owner's Ryzen/TITAN measurement; native and actual graphical lanes have different host costs and start/pacing semantics.

[Original portable evaluator artifact 15935642434](https://github.com/techrote/cybersand/actions/runs/47527202385/artifacts/15935642434), outer SHA-256 `2df5ffda8d9682dba8039f48062babb2b86c2a7312dd776ce5863e8b91e5fffc`. Inner `CyberSand-Water-Dynamics-006-54f5c6262127-Windows.zip` SHA-256 `180f905ef9ab407de0c4c964c0d8d4de588f47a0530b6aab742877603d195ce3`, all 1603 manifest files independently verified, native DLL `a72135b359bf08f68ee8c8c9379db3e80bd548ffa4f4f122e52c934bd3568132`, source and tree match. Retain this archive; no replacement until changed executable sources are qualified. No physical owner acceptance.

## Native custody

| Artifact | Workload | SHA-256 |
|---|---|---|
| [15935777483](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15935777483) | lip | `5a3f34957fc3e5302556d1d2e08a8e588c0234480e6443ee33422965c816b84a` |
| [15936116925](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15936116925) | gorge | `3f79cbe3f87e6c4aa54f580c8fc986f214063f949d900596c550d77d5faaa47d` |
| [15936942127](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15936942127) | canal | `729d63ad5c6e4cfda181e6443c0281e953d0ce01999ce33304ed4a16bf280a93` |
| [15936409068](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15936409068) | reservoir | `dcc21968d4fd9eef2565ce3feb181d03be5dbdad24f923fd45795ddc1ad4f755` |
| [15936466762](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15936466762) | gorge 2× | `3dc23b4897839c8e7c986adeaf2b268171e7cc7e853eda84d6ddc1b8a2a10f48` |
| [15937049392](https://github.com/techrote/cybersand/actions/runs/47527202357/artifacts/15937049392) | reservoir 2× | `0682166b4365b9174ad9f74fb4fb55c30b57a609266135e398bc406eedd37a1b` |
| [15936310388](https://github.com/techrote/cybersand/actions/runs/47527202396/artifacts/15936310388) | short canal | `0285fd5afdfc39f5e75adb4c04bada39ae936905a437c00963c92408270596c0` |
| [15936165286](https://github.com/techrote/cybersand/actions/runs/47527202396/artifacts/15936165286) | short lip 4w | `a5e45e06f9c7e0a2fe01642709b9758b7998e09e2d86dab8f5632619b24fd074` |
| [15935940944](https://github.com/techrote/cybersand/actions/runs/47527202396/artifacts/15935940944) | short lip 1w | `ebefcfdd7ed4718ddf171345413c77f012c7a50e986cee0a78ec1f40af373497` |
| [15935821299](https://github.com/techrote/cybersand/actions/runs/47527202396/artifacts/15935821299) | short gorge fine | `eaa0c2771dfc9fe2678f383baa6aa502e256845759053a643f6b9db3ba0d5dc8` |
| [15935602523](https://github.com/techrote/cybersand/actions/runs/47527202396/artifacts/15935602523) | short gorge ordinary | `870c752db73b085d5aa0d7cbdc28e45bb450b531697659d781b5dd679524f20f` |

## Bounded implementation experiment

The main PF inertia cost is beyond prepared heads. The B2 row pass previously filled pressure samples for extra transport-only sweeps and calculated a gradient even when acceleration is prohibited. Trial compile-only switch `CYBERSAND_EXPERIMENT_BULK_PRUNE_TRANSPORT_SAMPLES` removes these unnecessary reads and calculations in the extra sweeps and skips unused gradient evaluation for airborne Water. Sweep 0 still computes samples (including gas gauges and real-face tests) and the same acceleration; all movement/acceptance, friction, scheduling, ledger, wake and parcel admission remain unchanged. No new allocation or capacity. Default-off path is retained. This is a hypothesis for exact optimisation, not a proven speedup. Source-matched reference/candidate ABBA timings plus exact configuration, ledger and checkpoint-state streams on actual native World required. Negative or statistically inconclusive performance results retained. No integration into the owner evaluator until separately qualified.

## Resource and qualification ledger

Intake 2026-12-05 17:56:16 UTC: overlay 32 GiB, 30 GiB available, 2,096,988 free inodes, 5 logical CPUs / 4 CPU quota, 5.8 GiB RAM / 4 GiB cgroup limit, 3 GiB shared memory, no swap. GCC and Clang available; no local GitHub DNS, no local Godot/MinGW/project checkout found; earlier original ZIPs recovered. Connector retrieval available. Original Windows ZIP reused, no new local dependencies fetched. At 18:01:45 UTC raw reduction complete. Local execution was Python verification only; no native or Godot execution locally. Existing native/app passes remain bound to frozen source, changed trial code not yet qualified. No edits to #929/#932/#951 or mainline, no Ready promotion or defaults change.
