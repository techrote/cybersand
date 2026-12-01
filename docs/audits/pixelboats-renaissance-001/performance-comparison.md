---
title: Pixelboats Renaissance performance comparison
status: Current
document-kind: audit
scope: Baseline and intermediate comparisons with final C8 source-bound large-world qualification
canonical-for: [pixelboats-renaissance-performance-comparison]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixelboats-large-worlds.md, ../../operations/pixelboats-evaluation.md]
---

# Pixelboats Renaissance performance comparison

**Final C8 passed both complete source application campaigns, including the
actual principal-world journey, separate graphical views and strict compact and
principal fresh-process wet voyages.** The tested application source is
`4a86ff073231651fb3a0a6db94e360dbc68f5d6f`.

Actual graphical play measured **2.950 FPS on hosted Linux and 1.924 FPS on hosted
Windows**. The full headless journeys measured **11.988 and 14.743 native steps/s**,
respectively. These are different workloads; neither establishes responsive
60 FPS operation or owner acceptance. The independently extracted evaluator is
qualified separately in the release record. The owner's physical Windows
evaluation remains required.

The historical rows retain the baseline, intermediate failures and subsequent
repairs. They are not replaced by the final passes.

All dimensions below are **height × width**. Internal runtime arrays use width
first. Rates describe the named workload and measurement scope. Results from
different hosted runners are not an isolated measure of optimization speedup.

## Contents

- [Sources and comparison limits](#sources-and-comparison-limits) — Exact revisions, original evidence and what can be compared.
- [Compact graphical Workbench](#compact-graphical-workbench) — Historical and new vessels under the named 512×512 phases.
- [Seven-canvas native campaign](#seven-canvas-native-campaign) — Cellular throughput, initialization and measured latency distributions.
- [Principal-world journey and display](#principal-world-journey-and-display) — Actual navigation and separately measured graphical presentation.
- [Persistence costs and correctness](#persistence-costs-and-correctness) — Native disk checkpoint timing and the distinct integrated voyage gate.
- [Memory accounting](#memory-accounting) — Native components, Godot accounting and the limits of available process measurements.
- [Controlled implementation comparisons](#controlled-implementation-comparisons) — Paired authored-box and construction-memory experiments.
- [Interpretation and remaining measurements](#interpretation-and-remaining-measurements) — Supported conclusions and explicit final qualification work.

## Sources and comparison limits

| Stage | Exact source revision | Original campaign | Interpretation |
|---|---|---|---|
| Baseline / predecessor | `99a28299703b94bb4403b27c2cfcd88852e134f1` | [Run 46454022942](https://github.com/techrote/cybersand/actions/runs/46454022942) | Historical graphical component passed on both platforms; the complete workflow was not green. |
| Intermediate / C2 | `894abf01ebb4202e78f91071690319914884c922` | [Run 46538398036](https://github.com/techrote/cybersand/actions/runs/46538398036) | Native canvas and compact components passed; unarmed full-route fixture failed. |
| Candidate four / C4 | `563142590f82148544493495420bd9a4d4e27981` | [Run 46549307404](https://github.com/techrote/cybersand/actions/runs/46549307404) | Both real full routes and graphical witnesses passed; exact paused UI voyage state still failed. |
| Candidate five / C5 | `c01e5b57193c87608dea96ecaa57b60e2fc2cd4f` | [Run 46555591909](https://github.com/techrote/cybersand/actions/runs/46555591909) | Both source application campaigns passed, including exact integrated voyages; separate extracted evaluator failed. |
| Candidate six / C6 | `15ca37b234f6894b8150962ce9d9e65ff1b90306` | [Run 46560013326](https://github.com/techrote/cybersand/actions/runs/46560013326) | Both complete source application campaigns passed; the later launcher correction and laboratory default-value fix are not present. |
| Candidate seven / C7 | `39c844be80c6bc9c34f5113eec8a7ddee2197d98` | [Run 46564670288](https://github.com/techrote/cybersand/actions/runs/46564670288) | Both source campaigns passed after the launcher repair; extracted-package qualification remains a separate gate. |
| Final candidate / C8 | `4a86ff073231651fb3a0a6db94e360dbc68f5d6f` | [Run 46567484613](https://github.com/techrote/cybersand/actions/runs/46567484613) | Both complete source application campaigns passed, including the actual full route, graphical views and strict compact/principal voyages. |

The [baseline record](baseline-graphical-ci.json) preserves original Linux and
Windows job/artifact identities and native hashes. The [C2 Linux](candidate2-native-canvas-ci.json)
and [C2 Windows](candidate2-native-canvas-windows-ci.json) records retain complete
native rows and failed-route evidence. The [C4 Linux](candidate4-large-world-linux-ci.json)
and [C4 Windows](candidate4-large-world-windows-ci.json) records preserve the
original decoded journey/display footers, every crossing, all seven native rows,
runtime hashes and original artifact digests. The [C5 Linux](candidate5-large-world-linux-ci.json)
and [C5 Windows](candidate5-large-world-windows-ci.json) records add the repaired
checkpoint and integrated-save measurements while preserving their actual,
variable hosted rates. The [C6 Linux](candidate6-large-world-linux-ci.json)
and [C6 Windows](candidate6-large-world-windows-ci.json) records preserve the subsequent complete source passes. The [C7 Linux](candidate7-large-world-linux-ci.json)
and [C7 Windows](candidate7-large-world-windows-ci.json) records retain the launcher-repair campaign,
including its measured rates, without replacing the earlier evidence. The comparison
tables emphasize the baseline, major integration checkpoints and final C8; complete
C7 rows remain in those original decoded records. Final C8 results are bound
separately in the [C8 Linux](candidate8-large-world-linux-ci.json) and
[C8 Windows](candidate8-large-world-windows-ci.json) records, even where a native
binary is byte-identical to an earlier candidate.

The engine was official Godot 4.7 stable, source hash
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`. Graphical Linux evidence used Mesa
llvmpipe; Windows evidence used ANGLE over Microsoft Basic Render Driver.
These are software rendering configurations, not the owner's NVIDIA TITAN RTX.

The final C8 source is `4a86ff073231651fb3a0a6db94e360dbc68f5d6f`.
Both complete source campaigns passed. Its independently attested native binaries are:

| Platform | Native SHA-256 | File bytes |
|---|---|---:|
| Linux | `911644a787cb5c0f90989cb0859ca99d56cd11d8da3ad04712eea562c00c8a98` | 5,804,392 |
| Windows | `75370a089a1bbc66ac9296fb6e3d654197e3fe3e521d4b1f1a843c551fa33b14` | 7,048,192 |

A later documentation-only PR head does not change which source and binaries
were used for these runtime measurements.

The historical flotation material recipe is retained at 512×512. The baseline
has one hull; Renaissance uses a five-body vessel with equipment and additional
mechanics. Baseline publication used Main's full-image default; C2 and later candidates selected
the existing automatic regional publication path. Runner hardware, load, build
environment and complete phase sets were not controlled between campaigns.
Neither complete-suite elapsed time nor a ratio between these hosted rates
establishes a causal speedup.

A **semantic step** is an actual native World tick. A **physical step** is an
actual Rapier/Godot actor step. Render FPS is reported only for a graphical
process. Historical phase FPS, frame-ms and upload-ms are observed samples;
they are not whole-phase percentile distributions. The dedicated principal-world display
case instead counts rendered frames over an explicit timed play interval.

## Compact graphical Workbench

These are the same named calm and forward-throttle phases in the actual shared
Workbench. Every row is graphical and uses the software renderer identified
above. Static memory is Godot's accounting, expressed in MiB.

| Stage/platform | H×W | Workload | Native steps/s | Sampled render FPS | Sampled frame ms | Sampled upload ms | Godot static MiB |
|---|---:|---|---:|---:|---:|---:|---:|
| Baseline Linux | 512×512 | Calm settling | 6.155 | 4 | 145.56 | 0.541 | 132.44 |
| Baseline Linux | 512×512 | Forward throttle | 6.456 | 4 | 145.83 | 0.483 | 132.62 |
| Baseline Windows | 512×512 | Calm settling | 7.000 | 2 | 117.67 | 23.656 | 136.80 |
| Baseline Windows | 512×512 | Forward throttle | 6.956 | 2 | 135.67 | 57.860 | 136.46 |
| C2 Linux | 512×512 | Calm settling | 8.316 | 5 | 140.64 | 1.898 | 136.85 |
| C2 Linux | 512×512 | Forward throttle | 8.372 | 5 | 130.94 | 1.363 | 137.19 |
| C2 Windows | 512×512 | Calm settling | 7.824 | 3 | 133.33 | 0.784 | 140.65 |
| C2 Windows | 512×512 | Forward throttle | 8.157 | 3 | 138.26 | 0.991 | 140.86 |
| C4 Linux | 512×512 | Calm settling | 5.960 | 3 | 137.04 | 1.134 | 137.06 |
| C4 Linux | 512×512 | Forward throttle | 6.251 | 3 | 135.27 | 1.303 | 137.39 |
| C4 Windows | 512×512 | Calm settling | 9.007 | 3 | 106.85 | 0.861 | 140.92 |
| C4 Windows | 512×512 | Forward throttle | 9.216 | 3 | 133.33 | 0.839 | 140.99 |
| C5 Linux | 512×512 | Calm settling | 5.691 | 3 | 141.67 | 2.972 | 137.07 |
| C5 Linux | 512×512 | Forward throttle | 6.269 | 3 | 131.32 | 2.293 | 137.51 |
| C5 Windows | 512×512 | Calm settling | 5.178 | 3 | 38.16 | 1.075 | 140.87 |
| C5 Windows | 512×512 | Forward throttle | 7.753 | 2 | 136.06 | 1.130 | 141.06 |
| C6 Linux | 512×512 | Calm settling | 8.255 | 4 | 142.10 | 1.223 | 137.11 |
| C6 Linux | 512×512 | Forward throttle | 8.942 | 6 | 119.43 | 2.041 | 137.39 |
| C6 Windows | 512×512 | Calm settling | 5.712 | 3 | 134.37 | 0.986 | 140.90 |
| C6 Windows | 512×512 | Forward throttle | 7.216 | 3 | 132.27 | 1.159 | 141.10 |
| C8 Linux | 512×512 | Calm settling | 6.371 | 4 | 130.70 | 1.268 | 137.31 |
| C8 Linux | 512×512 | Forward throttle | 6.355 | 4 | 139.39 | 1.395 | 137.53 |
| C8 Windows | 512×512 | Calm settling | 5.676 | 1 | 140.34 | 1.214 | 141.06 |
| C8 Windows | 512×512 | Forward throttle | 5.643 | 2 | 129.50 | 0.963 | 141.07 |

The C4 Linux calm phase is slower than C2 Linux while C4 Windows is faster than
C2 Windows. Both observations are retained. They do not support a blanket claim
that the final implementation improved all end-to-end rates. See the original
phase records for exact step totals and intervals.

The following maximum gaps span the complete Workbench fixture, including
world construction, replacement, editing and laboratory phases. They are
**not** ordinary-play P99 frame times, and should not be compared as identical
workloads because the later suites contain more phases.

| Stage/platform | Component assertions | Maximum observed whole-suite frame gap, s |
|---|---:|---:|
| Baseline Linux | 156 | 5.186 |
| Baseline Windows | 156 | 46.458 |
| C2 Linux | 227 | 4.275 |
| C2 Windows | 227 | 33.230 |
| C4 Linux | 252 | 5.446 |
| C4 Windows | 252 | 25.853 |
| C5 Linux | 252 | 6.982 |
| C5 Windows | 252 | 39.592 |
| C6 Linux | 262 | 4.266 |
| C6 Windows | 262 | 35.650 |
| C8 Linux | 265 | 5.277 |
| C8 Windows | 265 | 37.907 |

The native latency distributions below are measured distributions. Equivalent
whole-phase graphical frame-time distributions were not recorded in these
archived fixtures.
Isolated constraint, dynamic-mass-update, buoyancy-sampling and compartment-update
durations are not separately archived. Compound phase intervals include their
actual runtime work and must not be presented as isolated subsystem benchmarks.

### Final C8 compound workloads

These intervals come from the same qualified Workbench and fresh-process voyage
fixtures. The graphical cases retain ordinary owners and UI; the laboratory
intervals include the visible panel. Anchored ingress uses the actual headless
Main/Rapier/native owners. They are bounded phase measurements, not isolated
costs of a single force, constraint or reservoir. A different phase can have a
different active-water population, so phase rates are not causal comparisons.

| Platform | H×W | Actual workload | Presentation | Native / physical ticks | Elapsed s | Native steps/s | Sampled FPS |
| --- | ---: | --- | --- | ---: | ---: | ---: | ---: |
| C8 Linux | 512×512 | thrust with Unweight and Brace | Graphical | 72 / 73 | 11.182 | 6.439 | 4 |
| C8 Linux | 512×512 | loaded flotation | Graphical | 119 / 121 | 20.107 | 5.918 | 3 |
| C8 Linux | 512×512 | Lab scheduled Pump hold | Graphical | 149 / 150 | 44.815 | 3.325 | 3 |
| C8 Linux | 512×512 | Lab ballast redistribution | Graphical | 280 / 280 | 83.992 | 3.334 | 3 |
| C8 Linux | 512×768 | inlet wave propagation | Graphical | 179 / 180 | 35.444 | 5.050 | 3 |
| C8 Linux | 512×768 | wave play after live edit | Graphical | 90 / 90 | 18.916 | 4.758 | 3 |
| C8 Linux | 512×512 | Anchored Pump and cellular ingress | Headless | 181 / 180 | 3.002 | 60.297 | N/A |
| C8 Linux | 1024×8192 | Anchored Pump and cellular ingress | Headless | 181 / 180 | 7.866 | 23.009 | N/A |
| C8 Windows | 512×512 | thrust with Unweight and Brace | Graphical | 73 / 72 | 14.192 | 5.144 | 2 |
| C8 Windows | 512×512 | loaded flotation | Graphical | 120 / 122 | 21.082 | 5.692 | 2 |
| C8 Windows | 512×512 | Lab scheduled Pump hold | Graphical | 149 / 152 | 21.165 | 7.040 | 2 |
| C8 Windows | 512×512 | Lab ballast redistribution | Graphical | 281 / 284 | 38.917 | 7.220 | 2 |
| C8 Windows | 512×768 | inlet wave propagation | Graphical | 179 / 181 | 23.092 | 7.752 | 3 |
| C8 Windows | 512×768 | wave play after live edit | Graphical | 89 / 90 | 11.777 | 7.557 | 3 |
| C8 Windows | 512×512 | Anchored Pump and cellular ingress | Headless | 181 / 180 | 3.002 | 60.300 | N/A |
| C8 Windows | 1024×8192 | Anchored Pump and cellular ingress | Headless | 179 / 180 | 6.431 | 27.832 | N/A |

## Seven-canvas native campaign

This workload constructs the actual Long Coast terrain and finite Water recipe
at every preset, runs an active water driver, warms up for 64 semantic ticks,
then measures 128 ticks per canvas. It requests and observes four native workers.
There are no Rapier bodies and no GPU presentation in this campaign.
**Rendered FPS is N/A for every row.** Baseline support for the principal world
did not exist, so no historical 8192-wide runtime number is invented.

### Native semantic throughput

Intermediate canvas admission and first complete journey:

| H×W | Cellular positions | C2 Linux steps/s | C2 Windows steps/s | C4 Linux steps/s | C4 Windows steps/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| 512×512 | 262,144 | 250.659 | 254.456 | 204.044 | 387.918 |
| 512×768 | 393,216 | 239.672 | 227.756 | 161.297 | 291.068 |
| 512×2048 | 1,048,576 | 125.991 | 148.495 | 90.786 | 168.751 |
| 1024×1024 | 1,048,576 | 153.726 | 164.372 | 104.267 | 196.344 |
| 1024×2048 | 2,097,152 | 107.234 | 129.010 | 78.433 | 139.609 |
| 1024×4096 | 4,194,304 | 90.868 | 104.206 | 62.812 | 116.666 |
| 1024×8192 | 8,388,608 | 77.635 | 83.906 | 53.453 | 104.117 |

Subsequent source candidates, measured independently:

| H×W | Cellular positions | C5 Linux steps/s | C5 Windows steps/s | C6 Linux steps/s | C6 Windows steps/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| 512×512 | 262,144 | 207.466 | 290.170 | 246.325 | 289.612 |
| 512×768 | 393,216 | 155.078 | 214.254 | 244.589 | 215.926 |
| 512×2048 | 1,048,576 | 89.812 | 123.426 | 129.572 | 124.205 |
| 1024×1024 | 1,048,576 | 104.740 | 142.986 | 157.307 | 142.865 |
| 1024×2048 | 2,097,152 | 77.384 | 106.971 | 105.495 | 107.196 |
| 1024×4096 | 4,194,304 | 61.893 | 86.645 | 90.595 | 86.626 |
| 1024×8192 | 8,388,608 | 53.360 | 73.126 | 77.550 | 73.093 |

Final C8, with the same explicit native-only scope:

| H×W | Cellular positions | C8 Linux native steps/s | C8 Windows native steps/s |
| --- | ---: | ---: | ---: |
| 512×512 | 262,144 | 209.941 | 288.645 |
| 512×768 | 393,216 | 169.323 | 213.302 |
| 512×2048 | 1,048,576 | 95.973 | 122.879 |
| 1024×1024 | 1,048,576 | 109.976 | 143.180 |
| 1024×2048 | 2,097,152 | 82.553 | 106.248 |
| 1024×4096 | 4,194,304 | 66.740 | 86.252 |
| 1024×8192 | 8,388,608 | 56.157 | 72.510 |

Each of these campaigns passed 4,074 checks. The principal recipe contains
886,509 Water cells carrying 225,278,475 quantity units at the measured boundary.
It is not an empty sleeping-world allocation benchmark. It nevertheless remains
a bounded 128-tick measurement, not a long-duration soak or gameplay-rate proxy.

### Native step distributions and initialization

All latency values are milliseconds; initialization is seconds. P50/P95/P99
come from the 128 measured native steps. Initialization is actual private native
World preparation and adoption, not graphical application startup.
The historical table retains the principal-world rows; the source records linked
above preserve all seven latency and initialization rows per platform. Final C8
rows below cover every supported preset.

| Stage/platform | H×W | P50 ms | P95 ms | P99 ms | Maximum ms | Native init s |
|---|---:|---:|---:|---:|---:|---:|
| C2 Linux | 1024×8192 | 12.683 | 15.584 | 16.067 | 16.630 | 2.623 |
| C2 Windows | 1024×8192 | 11.539 | 14.284 | 15.841 | 23.927 | 2.051 |
| C4 Linux | 1024×8192 | 18.143 | 20.325 | 23.131 | 25.824 | 3.490 |
| C4 Windows | 1024×8192 | 9.345 | 10.423 | 11.138 | 11.175 | 1.841 |
| C5 Linux | 1024×8192 | 18.246 | 20.612 | 21.413 | 23.188 | 3.544 |
| C5 Windows | 1024×8192 | 13.328 | 14.597 | 14.773 | 14.804 | 2.426 |
| C6 Linux | 1024×8192 | 12.479 | 15.314 | 16.043 | 16.134 | 2.643 |
| C6 Windows | 1024×8192 | 13.264 | 14.571 | 18.871 | 19.893 | 2.430 |

Final C8:

| Stage/platform | H×W | P50 ms | P95 ms | P99 ms | Maximum ms | Native init s |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| C8 Linux | 512×512 | 4.640 | 4.791 | 4.871 | 5.615 | 0.172 |
| C8 Linux | 512×768 | 5.738 | 6.176 | 6.663 | 7.136 | 0.217 |
| C8 Linux | 512×2048 | 9.989 | 11.636 | 12.214 | 14.952 | 0.480 |
| C8 Linux | 1024×1024 | 8.847 | 9.448 | 9.872 | 10.148 | 0.473 |
| C8 Linux | 1024×2048 | 11.849 | 13.011 | 13.433 | 14.139 | 0.887 |
| C8 Linux | 1024×4096 | 14.463 | 16.936 | 18.666 | 20.137 | 1.730 |
| C8 Linux | 1024×8192 | 17.126 | 19.989 | 20.452 | 23.170 | 3.425 |
| C8 Windows | 512×512 | 3.365 | 3.458 | 3.557 | 3.767 | 0.125 |
| C8 Windows | 512×768 | 4.568 | 4.693 | 4.845 | 5.045 | 0.163 |
| C8 Windows | 512×2048 | 7.811 | 9.124 | 9.198 | 9.204 | 0.352 |
| C8 Windows | 1024×1024 | 6.845 | 7.048 | 7.208 | 7.217 | 0.348 |
| C8 Windows | 1024×2048 | 9.143 | 10.131 | 10.294 | 10.304 | 0.644 |
| C8 Windows | 1024×4096 | 11.130 | 12.928 | 13.394 | 13.406 | 1.238 |
| C8 Windows | 1024×8192 | 13.455 | 14.825 | 14.905 | 15.105 | 2.433 |

On the principal world, the recorded comparison campaigns retained at most 19 dirty material
patches, no full-refresh material packets in the measured run, and 127 local
terrain-edit witnesses at internal 64-cell boundaries. Full initialization and
explicit refreshes remain allowed full-domain work. The local-edit test refuses
an unnecessary full-world terrain-mask rebuild.

The C4 principal render-packet P95 was
0.248 ms on Linux and
0.133 ms on Windows.
This measures construction/publication of native CPU packets; it excludes GPU
upload and display completion.

## Principal-world journey and display

### Actual end-to-end navigation

Every row below uses the complete 1024×8192 Long Coast and the actual Main,
native cellular owner, Rapier vessel and ordinary controls. C2 did not arm its
held controls after Play, so its drift near the starting harbour is retained as
a failed witness. C4 waits for neutral rearm and explicitly observes throttle
and Brace reaching the real vessel before measuring the journey.

| Stage/platform | Execution | Outcome | Native / physical ticks | Wall s | Native steps/s | Furthest x | Render FPS |
|---|---|---|---:|---:|---:|---:|---:|
| C2 Linux | Software graphical | FAIL: controls never armed | 3,729 / 3,730 | 884.197 | 4.217 | 169.995 | 4 sampled |
| C2 Windows | Software graphical | FAIL: controls never armed | 3,933 / 3,935 | 827.390 | 4.754 | 169.993 | 2 sampled |
| C4 Linux | Headless actual runtime | PASS | 16,996 / 16,997 | 1431.525 | 11.873 | 7984.122 | N/A |
| C4 Windows | Headless actual runtime | PASS | 16,963 / 16,964 | 889.152 | 19.078 | 7984.417 | N/A |
| C5 Linux | Actual Main + native + Rapier; headless | PASS | 16,996 / 16,997 | 1604.044 | 10.596 | 7984.122 | N/A |
| C5 Windows | Actual Main + native + Rapier; headless | PASS | 17,057 / 17,057 | 1182.584 | 14.423 | 7984.389 | N/A |
| C6 Linux | Actual Main + native + Rapier; headless | PASS | 16,997 / 16,997 | 1129.210 | 15.052 | 7984.122 | N/A |
| C6 Windows | Actual Main + native + Rapier; headless | PASS | 16,964 / 16,964 | 1147.233 | 14.787 | 7984.417 | N/A |
| C8 Linux | Actual Main + native + Rapier; headless | PASS | 16,997 / 16,997 | 1417.841 | 11.988 | 7984.122 | N/A |
| C8 Windows | Actual Main + native + Rapier; headless | PASS | 16,964 / 16,964 | 1150.657 | 14.743 | 7984.417 | N/A |

Both C4 journeys started at approximately x168 and reached the required harbour
at x7984. Each recorded **122 actual forward internal 64-cell transitions**.
The raw array has 123 entries because its first entry records the initial
region (`from=-1`); that entry is not a boundary crossing. The 122 transitions
are contiguous, with no omitted region or body teleport.

C4 Linux passed 68,129 checks and C4 Windows passed 67,997. Initial and final
owned actor-session counts remained one actor, five rigid bodies and eight joints.
These are the session's rig/body/joint counts, not an independent global terrain-
collider inventory. Both verified
the actual far-edge paint receipt: all 113 requested cells were applied and the
specific authored target cell was confirmed. The two journeys represent about
283 simulated seconds, not hours of simulated operation.

For C8, Linux passed 68,129 journey checks and Windows passed 67,997; both
repeated the 122 contiguous transitions, far-edge material confirmation and
stable owned populations. The published `semantic_ticks` and `physical_ticks`
are already deltas from the starts captured by `traverse()`. Crossing records
instead contain absolute counters. Subtracting the initial crossing's counter
from the published deltas again would be incorrect; the original rates are
retained without that second subtraction.

The raw headless route footer still includes Godot's engine `render_fps`
monitor. That value is deliberately **not** promoted to presentation throughput.
The route's semantic steps/s describe the complete headless application workload
and are substantially below the native-only rates above.

### Actual graphical principal-world witness

The separate mandatory display case opens the actual principal world, makes
the far-edge edit through ordinary authoring, pilots with real controls, pauses
through both owner acknowledgements, captures ten landmark views after draw,
checks an in-view native Wall probe for each, resumes with the camera away from
the vessel, and retires the owners. It does not teleport the body.

| Stage/platform | H×W | Checks | Total native / physical ticks | Play rendered frames | Timed play s | Measured rendered FPS | Distinct views | Offscreen native / physical ticks |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| C4 Linux | 1024×8192 | 504 | 193 / 192 | 180 | 60.896 | 2.956 | 10 | 11 / 12 |
| C4 Windows | 1024×8192 | 310 | 196 / 197 | 85 | 28.630 | 2.969 | 10 | 11 / 15 |
| C5 Linux | 1024×8192 | 502 | 193 / 192 | 179 | 61.588 | 2.906 | 10 | 11 / 12 |
| C5 Windows | 1024×8192 | 314 | 197 / 196 | 86 | 43.412 | 1.981 | 10 | 13 / 14 |
| C6 Linux | 1024×8192 | 502 | 193 / 192 | 179 | 43.295 | 4.134 | 10 | 11 / 12 |
| C6 Windows | 1024×8192 | 312 | 196 / 197 | 87 | 43.832 | 1.985 | 10 | 12 / 16 |
| C8 Linux | 1024×8192 | 504 | 193 / 192 | 180 | 61.025 | 2.950 | 10 | 11 / 12 |
| C8 Windows | 1024×8192 | 308 | 199 / 197 | 85 | 44.177 | 1.924 | 10 | 15 / 15 |

The native/physical totals include setup and offscreen continuation; they are
not a separately measured semantic-throughput interval for the timed graphical
play phase. The display witness does not claim an end-to-end graphical journey.
The qualified graphical cases confirmed stable counts, all ten distinct camera images, native
probe correspondence, continued offscreen evolution and completed owner teardown.

The C4 Windows publication samples show ordinary updates touching 7–10 of 128
tiles, no whole-image fallback and no ordinary whole-GPU copy. Reported upload
work was approximately 4.7–5.6 ms in those samples; reported native tick time was
approximately 71.6–75.6 ms. The first history bootstrap legitimately copied a
full target. These bounded observations demonstrate regional publication is
being used; they do not measure GPU completion time or account for every
remaining main-thread image copy.

Actual C4 Windows principal captures 00, 03 and 09 were also visually inspected.
They showed coherent harbour, shallow-water and far-harbour material rendering,
including the deliberate far-edge authored block, without visible missing tiles.
The viewport crops omit UI and cannot establish camera feel, temporal shimmer
or owner-hardware quality. Separate Workbench/Physics Lab evidence covers UI. Final C8 Windows captures
00, 03, 06 and 09 were independently extracted from the SHA-256-verified source
artifact and visually inspected. The starting harbour, shallows, deep basin and
distant harbour were coherent, including the deliberate authored block. No
missing tiles were observed in those four still images. Their exact PNG hashes
and review limits are retained in the C8 Windows record.


### Residual CPU image ownership

Regional GPU publication does not remove every operation whose cost depends on
world area. On the ordinary Workbench patch path,
[Main at C8](https://github.com/techrote/cybersand/blob/4a86ff073231651fb3a0a6db94e360dbc68f5d6f/godot/scripts/main.gd)
retains the exact previous CPU image before changing the current image.
`_capture_previous_presentation_occupancy()` establishes this history;
`apply_render_patches_to_image()` writes the regional patches.

The pinned Godot implementation makes the timing of that cost more precise.
[Image's stored data](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/io/image.cpp),
[Resource duplication](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/io/resource.cpp),
[Variant duplication](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/variant/variant_setget.cpp)
and [Vector::duplicate](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/templates/vector.h)
initially share the packed bytes. The first partial `Image.blit_rect()` requests
writable storage; [CowData::_copy_on_write](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/templates/cowdata.h)
then detaches and copies the full vector because the previous image still owns it.

For the observed RG8 source this is a **16 MiB CPU plane** at 1024×8192. The
regional publisher's RGBA8 GPU plane is separately **32 MiB**. Its
[current and previous targets](https://github.com/techrote/cybersand/blob/4a86ff073231651fb3a0a6db94e360dbc68f5d6f/godot/scripts/blit_material_publisher.gd)
retain the full 8192×1024 extent; regional staging does not virtualize the target
across smaller independent textures. The actual display witnesses qualify the
tested Linux and Windows backends' ability to render that size, not every backend's
maximum texture capability. An exact whole-image
refresh uses `Image.set_data()`, so it does not require this same old-vector write
detachment. Its payload construction and GPU publication still have their own
costs. Main already skips optional full-plane equality comparisons and byte-cache
retention on the large active flight-pacing owner path.

C4 Windows reported 2.037–2.696 ms for the combined image-patch work in the
ordinary motion samples, compared with 71.611–75.627 ms for reported native work.
Those are bounded elapsed-call samples, not an isolated copy benchmark or a
complete frame-time decomposition. They do not establish that this residual
caused the hosted software-renderer frame rate.

The previous image must continue to match the GPU history after texture-slot
swaps, delayed acknowledgements, contact-clearance checks and structural fallback.
No speculative buffer-recycling change was introduced during release convergence.
The [source-bound rendering audit](rendering-locality-audit.json) preserves the
exact source identities, ownership chain and measurement limits.

## Persistence costs and correctness

The native-canvas campaign captures at native tick 192. Its principal CYPS block
is 184,079,314 bytes and its value-only checkpoint file is 184,081,212 bytes.
It reopens with one native worker after a four-worker source and requires exact
native physical-hash continuation for 16 further ticks.

| Stage/platform | Capture s | Disk write s | Disk read s | Restore s | Continued ticks / equality |
|---|---:|---:|---:|---:|---|
| C2 Linux | 2.105 | 0.124 | 0.203 | 3.217 | 16 / exact |
| C2 Windows | 1.709 | 0.616 | 0.109 | 2.727 | 16 / exact |
| C4 Linux | 2.926 | 0.246 | 0.247 | 4.201 | 16 / exact |
| C4 Windows | 1.488 | 0.617 | 0.098 | 2.437 | 16 / exact |
| C5 Linux | 2.978 | 0.263 | 0.270 | 4.288 | 16 / exact |
| C5 Windows | 2.013 | 0.630 | 0.113 | 3.217 | 16 / exact |
| C6 Linux | 2.112 | 0.124 | 0.201 | 3.225 | 16 / exact |
| C6 Windows | 2.037 | 0.640 | 0.113 | 3.203 | 16 / exact |
| C8 Linux | 2.918 | 0.252 | 0.248 | 4.219 | 16 / exact |
| C8 Windows | 2.009 | 0.627 | 0.113 | 3.208 | 16 / exact |

These operations have distinct scopes and should not be added to claim a
measured end-to-end UI-save latency. Capture includes native serialization and
capsule creation; disk timing belongs to the fixture's file operation; restore
includes the prepared native owner. The native-only checkpoint contains no
Rapier vessel and is separate from the complete UI voyage workflow.

Both C4 integrated voyage creators saved the real wet vessel and authored world.
Their fresh-process reopeners restored mass, compartments, equipment, terrain,
water-driver state and continued simulation, but failed the stricter paused
native byte/hash equality gate. Original C3 artifacts exposed exactly three
changed native payload bytes, now independently decoded as `WaveChunk.woken`
and both `dry_reset` flags in one occupied-body chunk. No geometry or material
payload change was found. The failed integrated workflow is not counted as a
persistence pass.

C5 prevents an unchanged paused physical sample from reinstalling the same
native mask. The [repair evidence](paused-checkpoint-wake-fix.json) records the
exact comparison and focused regression. A local source-matched GCC14/O0
diagnostic build passed all 501 checks, including 33 exact paused publications,
three changed-state counterexamples and actual resumed Water displacement.
Its 44.884-second test duration is **not a performance comparison** with the
pinned old build: compiler and optimization settings differ. The pinned C5
Linux and Windows builds subsequently passed the same 501-check regression
and both complete compact/principal fresh-process UI voyages.


### Integrated wet-voyage persistence

These are actual Main/Workbench saves with wet compartments, ballast, trim,
released payload, deployed drogue and a live laboratory anchor. The principal
case also retains the far-edge authored edit and active water-driver phase.
Exact equality refers to the native CYPS bytes and physical hash at the paused
restore boundary. The outer file also contains host/session metadata and need
not be byte-identical after reopening. Rapier contacts and solver caches are
reconstructed, so this is not a bit-exact Rapier-engine snapshot.

| Stage/platform | H×W | Native checkpoint bytes | Exact saved/restored native tick | Continued native tick / physical steps | Native bytes and hash |
|---|---:|---:|---:|---:|---|
| C5 Linux | 512×512 | 10,062,017 | 333 | 453 / 120 | Exact |
| C5 Linux | 1024×8192 | 184,104,998 | 333 | 452 / 120 | Exact |
| C5 Windows | 512×512 | 10,061,768 | 333 | 452 / 120 | Exact |
| C5 Windows | 1024×8192 | 184,104,137 | 332 | 451 / 120 | Exact |
| C6 Linux | 512×512 | 10,062,017 | 333 | 452 / 120 | Exact |
| C6 Linux | 1024×8192 | 184,104,998 | 333 | 453 / 120 | Exact |
| C6 Windows | 512×512 | 10,061,768 | 333 | 453 / 120 | Exact |
| C6 Windows | 1024×8192 | 184,104,137 | 332 | 451 / 120 | Exact |
| C8 Linux | 512×512 | 10,062,017 | 333 | 452 / 120 | Exact |
| C8 Linux | 1024×8192 | 184,104,998 | 333 | 452 / 120 | Exact |
| C8 Windows | 512×512 | 10,061,990 | 332 | 451 / 120 | Exact |
| C8 Windows | 1024×8192 | 184,104,238 | 333 | 453 / 120 | Exact |

| Stage/platform | H×W | Original save s | Paused re-save s | Whole creator fixture s | Whole reopener fixture s |
|---|---:|---:|---:|---:|---:|
| C5 Linux | 512×512 | 0.253 | 0.509 | 10.138 | 7.021 |
| C5 Linux | 1024×8192 | 4.364 | 4.258 | 40.166 | 28.857 |
| C5 Windows | 512×512 | 0.280 | 0.249 | 9.559 | 6.324 |
| C5 Windows | 1024×8192 | 3.536 | 3.575 | 30.951 | 23.129 |
| C6 Linux | 512×512 | 0.287 | 0.280 | 8.875 | 5.621 |
| C6 Linux | 1024×8192 | 3.104 | 3.071 | 28.845 | 21.531 |
| C6 Windows | 512×512 | 0.266 | 0.242 | 9.555 | 6.344 |
| C6 Windows | 1024×8192 | 3.485 | 3.573 | 31.344 | 23.054 |
| C8 Linux | 512×512 | 0.463 | 0.199 | 9.845 | 6.396 |
| C8 Linux | 1024×8192 | 4.321 | 4.223 | 38.277 | 27.663 |
| C8 Windows | 512×512 | 0.272 | 0.255 | 9.691 | 6.432 |
| C8 Windows | 1024×8192 | 3.483 | 3.439 | 31.243 | 22.910 |

The save operation has its own measured elapsed field. The restore report does
not. Whole reopener durations include process startup, reconstruction,
assertions, a second save and 120 physical steps; they must not be labelled
restore-only latency. The listed reopeners continued 119–120 actual native ticks; the original
footers retain each exact clock rather than forcing a single offset.

## Memory accounting

The native component counters below were identical for the recorded C2, C4, C5, C6 and C8 rows.
Resident chunks include the finite world's reserved halo. The component names
are retained from the runtime; neither column represents complete process RSS.

| H×W | Resident chunks | Active chunks at measured boundary | Reported resident-cell MiB | Reported Wave-side MiB |
|---|---:|---:|---:|---:|
| 512×512 | 36 | 7 | 5.63 | 5.16 |
| 512×768 | 48 | 9 | 7.51 | 6.87 |
| 512×2048 | 108 | 15 | 16.90 | 15.44 |
| 1024×1024 | 100 | 16 | 15.65 | 14.31 |
| 1024×2048 | 180 | 18 | 28.17 | 25.76 |
| 1024×4096 | 340 | 20 | 53.21 | 48.69 |
| 1024×8192 | 660 | 21 | 103.29 | 94.55 |

The principal world contains 8,388,608 cellular positions. Each extra byte per
position costs 8 MiB. The default RG8 CPU plane costs 16 MiB, and a full RGBA8
GPU plane costs 32 MiB before any second image,
history texture, staging storage or allocator overhead. The C4 graphical Windows
publication snapshot reported 203,161,605 bytes of allocated GPU resources
(approximately 193.75 MiB); this is the publisher's accounting rather
than an independent graphics-driver memory measurement.

| Actual principal workload | Initial MiB | Final MiB | Memory kind | Process peak RSS |
|---|---:|---:|---|---|
| C4 Linux headless journey | 190.54 | 205.84 | Godot static accounting | Not measured |
| C4 Windows headless journey | 193.33 | 209.29 | Godot static accounting | Not measured |
| C4 Linux graphical witness | 252.72 | 272.82 | Godot static accounting | Not measured |
| C4 Windows graphical witness | 256.61 | 277.32 | Godot static accounting | Not measured |
| C5 Linux headless journey | 190.54 | 205.83 | Godot static accounting | Not measured |
| C5 Linux graphical witness | 252.72 | 272.82 | Godot static accounting | Not measured |
| C5 Windows headless journey | 193.19 | 208.61 | Godot static accounting | Not measured |
| C5 Windows graphical witness | 256.66 | 276.92 | Godot static accounting | Not measured |
| C6 Linux headless journey | 174.85 | 206.53 | Godot static accounting | Not measured |
| C6 Linux graphical witness | 252.73 | 272.99 | Godot static accounting | Not measured |
| C6 Windows headless journey | 177.64 | 209.30 | Godot static accounting | Not measured |
| C6 Windows graphical witness | 256.64 | 277.65 | Godot static accounting | Not measured |
| C8 Linux headless journey | 174.85 | 205.85 | Godot static accounting | Not measured |
| C8 Linux graphical witness | 252.73 | 272.84 | Godot static accounting | Not measured |
| C8 Windows headless journey | 177.64 | 208.62 | Godot static accounting | Not measured |
| C8 Windows graphical witness | 256.62 | 277.13 | Godot static accounting | Not measured |

These start/end figures do not establish a process-memory plateau. They include
bounded histories and warmed caches but omit some native allocations and driver
storage. The full routes kept body and joint counts stable; unbounded lifecycle
growth was not observed in those bounded journeys, but no hour-scale memory soak
is claimed.

Earlier local large-world attempts were externally killed under constrained
shared-host conditions. Their partial progress and peak observations remain in
[the original attempt record](principal-voyage-attempts-local.json); they are
neither successful traversal evidence nor an owner-hardware minimum-RAM claim.

## Controlled implementation comparisons

Unlike the hosted end-to-end comparisons, these are targeted paired experiments
that isolate a specific implementation cost. Their limited scope is preserved.

### Canonical authored-box construction

A pinned-engine local witness built the same actual Long Coast recipe using
the retained cell-raster oracle and the new bounded vertical-band sweep,
comparing exact canonical rectangles. The local host was an AMD EPYC 7763.
There was one timing observation per arm/size; this is not a statistical
distribution or a native simulation benchmark.

| H×W | Original cell raster ms | Bounded box sweep ms |
|---|---:|---:|
| 512×512 | 23.987 | 1.486 |
| 512×768 | 33.892 | 1.903 |
| 512×2048 | 130.445 | 4.524 |
| 1024×1024 | 75.873 | 2.501 |
| 1024×2048 | 144.170 | 5.321 |
| 1024×4096 | 290.923 | 11.802 |
| 1024×8192 | 569.826 | 26.031 |

The [original initialization record](large-world-initialization-local.json)
preserves 253 equivalence checks, source hashes and exact timing observations.
Brush input and oversized interval-operation workloads retain the existing
fallback. Native cellular resolution and the authored material result are
unchanged.

### Consuming the disposable construction tuple vector

The [paired native experiment](prepared-move-local.json) used 3,525,000
24-byte construction tuples, three fresh-process repetitions per arm, identical
validation/receipts and the same diagnostic compiler settings. The detailed
[RSS measurements](prepared-move-memory-local.json) retain every arm.

| Arm | Median peak process RSS, MiB | Median elapsed s | Preserved identity |
|---|---:|---:|---|
| Retain/copy input | 163.19 | 1.455568 | Exact match in every repetition |
| Consume/move disposable input | 82.45 | 1.022746 | Exact match in every repetition |

The measured median peak-RSS reduction was
80.75 MiB for this
isolated operation. The equivalence witness passed 168 checks and 32 actual
native tick calls; 3,840 existing normalization assertions/frozen vectors also
passed. This does not claim an equivalent reduction in complete application
peak RSS. Receipt readback, transactional old/pending Worlds and final payload
ownership still allocate additional storage. The original diagnostic executable
hash was lost with its executor; the recovered evidence records that limitation
instead of inventing a binary identity.

## Interpretation and remaining measurements

The evidence supports selectable finite-world admission, bounded local terrain
updates, functioning regional publication, exact native-only Wave continuation,
and successful actual navigation across the complete principal world on both CI
platforms. It does not support a claim that 60 FPS or real-time 60-Hz coupled
navigation was achieved on the owner target.

The principal-world native-only C4 rates varied from 53.45 steps/s on Linux to
104.12 on Windows; complete headless journey rates were 11.87 and 19.08.
C4 graphical presentation was approximately 2.96–2.97 FPS on the two software
rendering devices. C5 measured 2.91 FPS on Linux and 1.98 FPS on Windows;
its full-route rates were 10.60 and 14.42 native steps/s. C5 Windows also
observed a 241.91 ms native-call sample during graphical motion. These slower
hosted observations are retained; they do not isolate a cause or establish a
code-induced regression. These are distinct workloads and hardware conditions, not
interchangeable measures of gameplay performance.

C8's exact source and native hashes, both complete source campaigns, fresh
compact/principal voyages, final graphical witnesses and physical routes are
recorded above. Its principal native-only rates were 56.16 steps/s on Linux and
72.51 on Windows; complete headless route rates were 11.99 and 14.74.
Actual graphical play measured 2.95 FPS and 1.92 FPS on the hosted software devices.
These final observations still do not establish the owner's target performance.
The separate release qualification owns packaged/extracted Windows verification;
source success alone is not its substitute. Physical measurements on Windows 11 /
Ryzen 5 5600X / TITAN RTX / 1920×1080 remain an owner requirement. Useful owner measurements
include real rendered-frame distributions, native and physical ticks per second,
complete process peak RSS, driver/GPU memory, initialization stalls and live
save/reopen latency. The source remains Draft/HOLD pending that physical evaluation.
