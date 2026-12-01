---
title: Pixelboats Renaissance performance comparison
status: Current
document-kind: audit
scope: Verified baseline, intermediate and candidate-four measurements; final requalification pending
canonical-for: [pixelboats-renaissance-performance-comparison]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixelboats-large-worlds.md, ../../operations/pixelboats-evaluation.md]
---

# Pixelboats Renaissance performance comparison

**The principal world has completed genuine end-to-end traversal on both Windows
and Linux CI. This report does not declare release qualification or 60 FPS.**
Candidate four passed the separate physical-journey, graphical, seven-canvas
native and ordinary Workbench component witnesses. Its complete application
campaign still failed the strict paused native checkpoint equality check.
Candidate five contains the reviewed correction; final candidate-five/candidate-six
requalification and the owner's physical Windows evaluation remain pending.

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
| Candidate five / C5 | `c01e5b57193c87608dea96ecaa57b60e2fc2cd4f` | [Run 46555591909](https://github.com/techrote/cybersand/actions/runs/46555591909) | Persistence fix; release measurements pending at this report's snapshot. |
| Final candidate / C6 | To be recorded by integration owner | Pending | Final qualification must cite its own exact source and runtime hashes. |

The [baseline record](baseline-graphical-ci.json) preserves original Linux and
Windows job/artifact identities and native hashes. The [C2 Linux](candidate2-native-canvas-ci.json)
and [C2 Windows](candidate2-native-canvas-windows-ci.json) records retain complete
native rows and failed-route evidence. The [C4 Linux](candidate4-large-world-linux-ci.json)
and [C4 Windows](candidate4-large-world-windows-ci.json) records preserve the
original decoded journey/display footers, every crossing, all seven native rows,
runtime hashes and original artifact digests.

The engine was official Godot 4.7 stable, source hash
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`. Graphical Linux evidence used Mesa
llvmpipe; Windows evidence used ANGLE over Microsoft Basic Render Driver.
These are software rendering configurations, not the owner's NVIDIA TITAN RTX.

The historical flotation material recipe is retained at 512×512. The baseline
has one hull; Renaissance uses a five-body vessel with equipment and additional
mechanics. Baseline publication used Main's full-image default; C2 and C4 selected
the existing automatic regional publication path. Runner hardware, load, build
environment and complete phase sets were not controlled between campaigns.
Neither complete-suite elapsed time nor a ratio between these hosted rates
establishes a causal speedup.

A **semantic step** is an actual native World tick. A **physical step** is an
actual Rapier/Godot actor step. Render FPS is reported only for a graphical
process. Historical phase FPS, frame-ms and upload-ms are observed samples;
they are not whole-phase percentile distributions. The dedicated C4 display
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

The native latency distributions below are measured distributions. Equivalent
whole-phase graphical frame-time distributions were not recorded in these
archived fixtures.

## Seven-canvas native campaign

This workload constructs the actual Long Coast terrain and finite Water recipe
at every preset, runs an active water driver, warms up for 64 semantic ticks,
then measures 128 ticks per canvas. It requests and observes four native workers.
There are no Rapier bodies and no GPU presentation in this campaign.
**Rendered FPS is N/A for every row.** Baseline support for the principal world
did not exist, so no historical 8192-wide runtime number is invented.

### Native semantic throughput

| H×W | Cellular positions | C2 Linux steps/s | C2 Windows steps/s | C4 Linux steps/s | C4 Windows steps/s |
|---|---:|---:|---:|---:|---:|
| 512×512 | 262,144 | 250.66 | 254.46 | 204.04 | 387.92 |
| 512×768 | 393,216 | 239.67 | 227.76 | 161.30 | 291.07 |
| 512×2048 | 1,048,576 | 125.99 | 148.50 | 90.79 | 168.75 |
| 1024×1024 | 1,048,576 | 153.73 | 164.37 | 104.27 | 196.34 |
| 1024×2048 | 2,097,152 | 107.23 | 129.01 | 78.43 | 139.61 |
| 1024×4096 | 4,194,304 | 90.87 | 104.21 | 62.81 | 116.67 |
| 1024×8192 | 8,388,608 | 77.64 | 83.91 | 53.45 | 104.12 |

Each of these campaigns passed 4,074 checks. The principal recipe contains
886,509 Water cells carrying 225,278,475 quantity units at the measured boundary.
It is not an empty sleeping-world allocation benchmark. It nevertheless remains
a bounded 128-tick measurement, not a long-duration soak or gameplay-rate proxy.

### Native step distributions and initialization

All latency values are milliseconds; initialization is seconds. P50/P95/P99
come from the 128 measured native steps. Initialization is actual private native
World preparation and adoption, not graphical application startup.

| Stage/platform | H×W | P50 ms | P95 ms | P99 ms | Maximum ms | Native init s |
|---|---:|---:|---:|---:|---:|---:|
| C2 Linux | 512×512 | 3.888 | 4.079 | 4.488 | 4.706 | 0.135 |
| C2 Linux | 512×768 | 3.900 | 4.955 | 5.348 | 6.860 | 0.170 |
| C2 Linux | 512×2048 | 7.655 | 9.218 | 9.562 | 9.916 | 0.373 |
| C2 Linux | 1024×1024 | 6.329 | 7.257 | 8.234 | 8.276 | 0.368 |
| C2 Linux | 1024×2048 | 9.090 | 10.514 | 11.097 | 11.130 | 0.684 |
| C2 Linux | 1024×4096 | 10.508 | 13.982 | 14.455 | 14.694 | 1.327 |
| C2 Linux | 1024×8192 | 12.683 | 15.584 | 16.067 | 16.630 | 2.623 |
| C2 Windows | 512×512 | 2.952 | 8.147 | 12.923 | 14.039 | 0.105 |
| C2 Windows | 512×768 | 3.812 | 7.529 | 9.742 | 10.517 | 0.137 |
| C2 Windows | 512×2048 | 6.302 | 8.073 | 9.621 | 11.825 | 0.317 |
| C2 Windows | 1024×1024 | 5.661 | 7.807 | 10.533 | 10.749 | 0.300 |
| C2 Windows | 1024×2048 | 7.411 | 8.984 | 11.234 | 12.862 | 0.560 |
| C2 Windows | 1024×4096 | 9.216 | 10.680 | 13.177 | 15.976 | 1.049 |
| C2 Windows | 1024×8192 | 11.539 | 14.284 | 15.841 | 23.927 | 2.051 |
| C4 Linux | 512×512 | 4.759 | 4.928 | 5.544 | 5.692 | 0.174 |
| C4 Linux | 512×768 | 6.061 | 6.264 | 6.419 | 7.154 | 0.222 |
| C4 Linux | 512×2048 | 10.559 | 12.194 | 13.355 | 14.697 | 0.488 |
| C4 Linux | 1024×1024 | 9.345 | 9.850 | 10.051 | 12.908 | 0.482 |
| C4 Linux | 1024×2048 | 12.231 | 13.857 | 14.183 | 15.401 | 0.890 |
| C4 Linux | 1024×4096 | 15.084 | 17.907 | 21.165 | 23.026 | 1.754 |
| C4 Linux | 1024×8192 | 18.143 | 20.325 | 23.131 | 25.824 | 3.490 |
| C4 Windows | 512×512 | 2.506 | 2.748 | 2.818 | 2.895 | 0.096 |
| C4 Windows | 512×768 | 3.350 | 3.600 | 3.711 | 3.753 | 0.122 |
| C4 Windows | 512×2048 | 5.764 | 6.480 | 6.583 | 6.657 | 0.263 |
| C4 Windows | 1024×1024 | 4.909 | 5.390 | 5.527 | 5.589 | 0.270 |
| C4 Windows | 1024×2048 | 6.848 | 7.763 | 8.560 | 8.904 | 0.521 |
| C4 Windows | 1024×4096 | 8.084 | 10.953 | 11.411 | 11.563 | 0.991 |
| C4 Windows | 1024×8192 | 9.345 | 10.423 | 11.138 | 11.175 | 1.841 |

On the principal world, all four campaigns recorded at most 19 dirty material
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

Both C4 journeys started at approximately x168 and reached the required harbour
at x7984. Each recorded **122 actual forward internal 64-cell transitions**.
The raw array has 123 entries because its first entry records the initial
region (`from=-1`); that entry is not a boundary crossing. The 122 transitions
are contiguous, with no omitted region or body teleport.

C4 Linux passed 68,129 checks and C4 Windows passed 67,997. Initial and final
counts remained one actor, five rigid bodies and eight joints. Both verified
the actual far-edge paint receipt: all 113 requested cells were applied and the
specific authored target cell was confirmed. The two journeys represent about
283 simulated seconds, not hours of simulated operation.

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

The native/physical totals include setup and offscreen continuation; they are
not a separately measured semantic-throughput interval for the timed graphical
play phase. The display witness does not claim an end-to-end graphical journey.
Both cases confirmed stable counts, all ten distinct camera images, native
probe correspondence, continued offscreen evolution and completed owner teardown.

The Windows publication samples show ordinary updates touching 7–10 of 128
tiles, no whole-image fallback and no ordinary whole-GPU copy. Reported upload
work was approximately 4.7–5.6 ms in those samples; reported native tick time was
approximately 71.6–75.6 ms. The first history bootstrap legitimately copied a
full target. These bounded observations demonstrate regional publication is
being used; they do not measure GPU completion time or account for every
remaining main-thread image copy.

Actual Windows principal captures 00, 03 and 09 were also visually inspected.
They showed coherent harbour, shallow-water and far-harbour material rendering,
including the deliberate far-edge authored block, without visible missing tiles.
The viewport crops omit UI and cannot establish camera feel, temporal shimmer
or owner-hardware quality. Separate Workbench/Physics Lab evidence covers UI.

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
pinned old build: compiler and optimization settings differ. Pinned final
Linux/Windows and complete compact/principal UI voyage qualification remain
required.

## Memory accounting

The native component counters below were identical for these C2 and C4 rows.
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
position costs 8 MiB, and a full RGBA8 plane costs 32 MiB before any second image,
history texture, staging storage or allocator overhead. The graphical Windows
publication snapshot reported 203,161,605 bytes of allocated GPU resources
(approximately 193.75 MiB); this is the publisher's accounting rather
than an independent graphics-driver memory measurement.

| Actual principal workload | Initial MiB | Final MiB | Memory kind | Process peak RSS |
|---|---:|---:|---|---|
| C4 Linux headless journey | 190.54 | 205.84 | Godot static accounting | Not measured |
| C4 Windows headless journey | 193.33 | 209.29 | Godot static accounting | Not measured |
| C4 Linux graphical witness | 252.72 | 272.82 | Godot static accounting | Not measured |
| C4 Windows graphical witness | 256.61 | 277.32 | Godot static accounting | Not measured |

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
Actual graphical presentation was approximately 2.96–2.97 FPS on the two software
rendering devices. These are distinct workloads and hardware conditions, not
interchangeable measures of gameplay performance.

Final qualification must record the C5/C6 exact tested source and native hashes,
fresh compact/principal voyage results, final graphical and physical route
results, packaged/extracted Windows verification, and the owner's Windows 11 /
Ryzen 5 5600X / TITAN RTX / 1920×1080 measurements. Useful owner measurements
include real rendered-frame distributions, native and physical ticks per second,
complete process peak RSS, driver/GPU memory, initialization stalls and live
save/reopen latency. The source remains Draft/HOLD pending that physical evaluation.
