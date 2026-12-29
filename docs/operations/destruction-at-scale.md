---
title: Destruction at Scale
document-kind: guide
status: Current
scope: Windows Vulkan comparisons for PRs 1083 and 1084, December 2026. TITAN RTX measurements, DevRig capture recipe and limits
canonical-for: [destruction-scale-evaluator, adjacent-bay-evidence, acidfall-scale-comparison]
last-reviewed: 2026-12-29
related-documents: [breakable-worlds.md, materials-reactions-light.md, collapse-theatre.md, ../architecture/objectshard-under-collapse.md]
---

# Destruction at Scale

## Busy Worlds · How do I compare the builds?

Use **Measure both.cmd** and **Reverse order.cmd** on a local extraction.
**Before** is [Pass II](https://github.com/techrote/cybersand/commit/d27811353e2aeb5f4c91e14baecaa2c5e9ce5152).
**After** is Busy Worlds. The [operator guide](../../tools/destruction/README.md)
specifies all seven starts. Keep pictures and detailed timing separate.
A mismatched census, release list, authored event, floor timing or wet
control excludes both samples from the comparative CSV files.
Use **Busy vs candidate.cmd** or **Busy reverse.cmd** to substitute
the initial draft as the reference. **Flood.cmd** compares the more
intense spillway with Pass II. Extraction does not require a checkout.
The archive retains the [original #1082 merge](https://github.com/techrote/cybersand/commit/b3878c35aadee8d4ba930aa3a68d120dda80390b).

### What caused the bad frames?

All numbers below come from matched falls. The initial draft used Windows
native SHA-256 `274f0610e1e7f2416f634467606d383928cefa6afefe2e3a3c646b8c3e15a4e5`.
The archive selection [b5f3d23c25](https://github.com/techrote/cybersand/commit/b5f3d23c25d2a7e8eaaecabeda6519cb5433b2d7)
and [published runtime](https://github.com/techrote/cybersand/commit/98c070a980d5950445de7af10e5ea04156b5b797)
retain the [native producer](https://github.com/techrote/cybersand/commit/57a8a3d1faedc2bb21e5bebb767df8099227f50d)
and [original guard](../audits/2026-12-29-busy-worlds-source-transition.md).

- With [cdca4ed434](https://github.com/techrote/cybersand/commit/cdca4ed434e9497a48de57ce9f9069cc820a4149)
  the Shelter roof frame fell from 66.8 to 56.8 ms and from 72.3 to 55.2.
  Extreme p99 rose from 22.4 to 26.1 and 22.9 to 26.7. The separate
  detailed pass cut World staging from 1,037 to 70 MiB but reversed the
  p95 result. Submitted bytes measure the payload, not physical bus traffic.
- Normal isolation added the new native DLL, detached packets and compact
  spans in steps, then reversed the order. End-to-end p99 rose from 26.48
  to 29.62 and 27.99 to 28.36 ms. Native and packet changes alone had mixed
  effects. On turn 322 the 34.17 ms gap included 14.82 before completion
  and 19.35 to first draw. Holding the native and packet work fixed,
  restoring full uploads on compact views took p99 from 25.06 to 23.51 and
  27.90 to 23.58. Larger World views retain exact sparse transfer.
- With [83c46b9be6](https://github.com/techrote/cybersand/commit/83c46b9be61e0474af90fa8e1e7e03c3873b8146)
  against Pass II, normal Main p99 was 24.3 → 22.7 and 23.8 → 22.2 ms.
  Worst-second completed turns/s improved 54.3 → 56.8 and 56.1 → 58.6.
  No change to lighting, camera, worker count or fracture decisions.

A separate diagnostic overlay keyed the same turn 322 to 36.04 ms
with compact spans. Worker wake took 0.017 ms and the owner joined for
0.033. Collection through finish took 6.85 including the join. Theatre
and notification took 9.76 including 8.64 for the edit. The next
preparation took 10.57 including 5.76 for native commit. The worker's
8.16 ms tick overlapped drawing. Measured GPU upload and scatter took
0.033 and 0.006 ms within a marked 5.24 ms GPU interval. The 30.83 ms
between marked intervals can include presentation or unmarked work.
The corresponding full-upload gap was 33.51 ms. This does not establish
a queue serialization problem. We left staging rotation out.

Lay and crumble now request the current immutable carrier fields and
use a packed structural lookup. Native still verifies the entire target.
Across 34 affected turns the isolated diagnostic cost of the read and
lookup fell from 38.33 to 1.96 ms in total. Only four of these turns
fell in 284–363. None was 313, 322 or 332. Reusing a post-edit census
saved about 2 ms across all 480 turns and was dropped.

### What did the collision and water probes rule out?

In late acidfall on the published draft, 1,899 tile requests included 415
deferrals, 1,484 rebuilds and 1,447 installations. Every installation
changed geometry. All 42,214 surviving rectangles retained their original
solver shape RID. Of 46,271 old rectangles, 4,057 left and 2,937 arrived.
A separate trace put scan and build at 0.053 and 0.045 ms per turn,
owner placement at 0.276 and immediate readback at 0.261. Scheduled checks
took 0.896. The 0.762 ms worker join and 0.509 ready idle measure different
waits. Neither isolates a solver mutex. We kept live checks intact.

Flood mirrors the breach into the same downstream pool at greater depth.
Both 5,184-cell slabs fall on turn one. The 1536 × 768 camera and probes
cover the left half. Crest, downstream pool, slab and gate samples change
at turns 44, 74, 81 and 91. Final grid water 354,711,891 plus 272,589
airborne units in 3,379 parcels accounts for all 354,984,480. No venting.
Both sides have the same state hash `2c16398cfb7cbe42`.

Against 83c46b9be6, the sole [active column change](https://github.com/techrote/cybersand/commit/0385934c3c984ee6dd81476985c96ac4a74ce219)
(local Windows `b2607f6b544e319f4c766c62d4cfe631795cfcc1e136018762f860f714745ae7`)
improved draws/s 49.4 → 58.4 and 49.8 → 57.7. Completed turns/s rose
49.3 → 57.2 and 48.7 → 56.0. P99 fell 34.4 → 28.3 and 37.7 → 29.0.
First-draw age rose 14.6 → 17.5 and 17.0 → 17.5 ms p95. From the
*previous* completion to this draw, p95 fell 43.0 → 38.7 and 46.0 → 41.9.
This includes the next turn. The peak material lag stayed at one turn.

On turns 41–100 the separate trace put columns at 13.61 → 6.92 ms.
Over 101–180 they took 9.57 → 6.17, while flux went 2.21 → 2.47,
apply 1.01 → 1.22 and Head Flow 1.35 → 1.58. Occupancy cost 3.19 → 3.15.
On average 1.30 million of 1.90 million visited rows used direct deep
head propagation, with 16,514 boundary faces, 24,594 units of boundary
transfer and 1,142 body pressure contributions per turn. Exposure,
spray, hull columns and all lateral transfers still run. Grouping the
residual faces and skipping zero-transfer rows failed to improve both
orders and remains outside the candidate.

## Destruction at Scale II · retained comparison

The second pass compares **Before** at [90865a1845](https://github.com/techrote/cybersand/commit/90865a18453dbf673bcbad8b73d8614c198dbb8f) against **After**. Use **Original** for the #1082 merge. The [native checkpoint](https://github.com/techrote/cybersand/commit/a387404f1ee8736d33fbf5d28a88a7dd10a29f2a) includes the second pass's live code and shaders. The verified Windows DLL has SHA-256 `53ee04592f692f77a9585cf5e5e679c113c4f4706798158788455d83c29b27ea`. The engine and Rapier pins in the first comparison are unchanged.

Run `Measure both.cmd` for the four main cases or `Reverse order.cmd` to run After first. Use `Trace both.cmd` separately to record worker, native, solver and GPU timings. See the [operator notes](../../tools/destruction/README.md) for the address, radius and camera of each intervention. Overlay publication and World texture serial are separate observations. The first draw using a published pair of poses can interpolate between them. A repeated draw may still move the slab. The trace ends at Godot's post-draw callback. It cannot measure monitor scanout.

### What changed in this pass?

* The [coordinator and World](../architecture/objectshard-under-collapse.md) preserve owner order in a partially repainted mask, scan current material under stationary poses and reuse chunk addresses during displacement. The old mask does not certify a dry World. Swift, Head Flow and growth have separate counters inside the World tick.
* Terrain updates consume the dirty, deferred and protected tile sets. The live solver checks changed shapes immediately. Reusing a terrain entry requires the same solver slot. A large release seeds its private inventory once and refreshes the contour at the end. The tests cover a partial edge, a claim that loses its witness and the first pressure on a hollowed block.
* In [Extreme](collapse-theatre.md) the comparison requires **L0 and R0 to release together on turn 242**. The early window ends on 241. The late pile has its own window at 413–463. A faster fall with either floor still held would fail the comparison.
* [Lighting](materials-reactions-light.md) classifies light paths and skips empty neighbourhoods in the existing passes. The shutter, moving silhouette and quality checks include smoke beyond the computed window. No preset changes are required.

## Second comparison on Main, 29 December 2026

The repeatable gain is **Shelter XL after the roof comes loose**. Extreme's pre-release p95 also improved. Across reversed runs the whole Theatre, its late pile and the late acidfall did **not** show a dependable frame or throughput gain. Keep DevRig's GTX 1650 SUPER pending. The lit test on Main used a window of 1920 × 1080, Forward+ Vulkan, Balanced, TITAN RTX driver 32.0.15.8180, Ryzen 5 5600X and six World workers. Godot 4.7 stable `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` and Rapier2D 0.35.2 were common. No changes to presets, simulation pace, worker default, 128-slot Breakable or 48-slot Extreme capacity.

The two orders below use uninstrumented normal presentation. Each arrow goes from 90865a1845 to the second pass, even where After ran first. Values are milliseconds per displayed frame at p95 and p99, lowest completed turns/s over intervals spanning at least one second, and the slowest 30-turn interval as start turn and ms/turn. Last column gives extra draws of a previously displayed pose pair. All 121, 480, 280 and 160 measured turn publications respectively reached a draw on both builds. Frame counts include incoming turn-zero pictures outside the late acid window.

| Scene and order | p95 / p99 | Worst second | Slowest 30 | Repeats |
| --- | --- | --- | --- | --- |
| Lit acid 500–620, Before first | 47.7 / 56.6 → 44.2 / 55.1 | 25.3 → 26.1 | 553 at 39.0 → 590 at 38.0 | 0 → 0 |
| Lit acid, After first | 47.6 / 53.4 → 50.1 / 55.3 | 25.5 → 23.7 | 590 at 38.9 → 590 at 41.7 | 0 → 0 |
| Extreme 1–480, Before first | 21.1 / 24.3 → 21.3 / 25.3 | 57.4 → 51.4 | 320 at 17.6 → 320 at 19.6 | 1 → 4 |
| Extreme, After first | 21.2 / 24.1 → 21.4 / 24.0 | 55.6 → 53.3 | 267 at 18.5 → 267 at 19.6 | 1 → 5 |
| Shelter 1–280, Before first | 43.6 / 57.3 → 43.0 / 52.7 | 19.8 → 21.0 | 209 at 48.9 → 217 at 47.3 | 185 → 165 |
| Shelter, After first | 47.3 / 58.4 → 43.6 / 55.9 | 17.7 → 20.6 | 199 at 52.8 → 202 at 47.2 | 157 → 144 |
| Shutter 1–160, Before first | 18.0 / 45.7 → 17.9 / 38.0 | 57.8 → 57.6 | 1 at 17.9 → 1 at 18.0 | 4 → 5 |
| Shutter, After first | 18.0 / 36.2 → 17.9 / 38.4 | 57.9 → 57.6 | 6 at 17.8 → 1 at 18.0 | 5 → 5 |

One additional check of the two disputed cases gave acid 44.5 / 53.2 → 51.6 / 57.6 and 25.4 → 23.5 turns/s. Extreme gave 23.3 / 27.8 → 21.8 / 24.9 and 48.8 → 48.6 turns/s. Treat small differences with caution. The original #1082 Extreme check ran at 22.7 / 27.7 and 46.8 turns/s, with **two sections still held** and 21,525 loose cells. That is a different fall.

### What happened on the expensive turns?

| Frame window | Before first, p95 / p99 | After first, p95 / p99 |
| --- | --- | --- |
| Extreme 216–241 | 24.6 / 26.0 → 19.9 / 25.1 | 21.0 / 24.0 → 18.7 / 21.8 |
| Extreme 413–463 | 20.1 / 21.2 → 20.3 / 21.3 | 20.0 / 23.1 → 22.2 / 23.0 |
| Shelter 82–101 | 58.8 / 75.6 → 53.2 / 76.5 | 58.4 / 67.5 → 56.3 / 64.6 |
| Shelter 102–280 | 43.8 / 56.4 → 42.7 / 51.4 | 47.3 / 56.8 → 42.8 / 50.9 |

The short windows give few samples. Their p99 is often the single longest gap. In both orders, both photo passes and both trace passes all four scenes matched 90865a1845 at **every completed turn** on loose count, moving count, cells, largest body, broken faces and held sections. First-seen body ID, turn, size and source position matched in order too. These checks allow subcell pose, particles and interpolation differences.

* Extreme's L0–R0 tie was struck, R0.2 overloaded and both floors went in the same 662-cell cut at 242 with zero turns queued. New pieces held 2,837 and 224 cells at 242 and 2,610 at 243. Long beams were still visible over the burning pile at 427. At 480, 45 bodies held 22,990 cells with none left supported by the show. Peak was 47. The candidate's turn 242 frame gap was 21.0 or 24.0 ms. It cannot explain the earlier slowdown.
* Shelter's header spill made a 60,901-cell section at (2494,435) on turn 88. More slabs of 49,596 and 39,390 cells followed on 91 and 93. The same liquid and descending roof remain visible. The first draw showing 88 took 19.4 or 23.7 ms from completion. That frame remained costly at 64.6 or 76.5 ms. At 280 there were 61 bodies and 313,969 cells.
* Both lit domes fell in Last City 5. A 19,961-cell release at 615 coincided with the largest frame in both Before runs. After still had 99 bodies, 77 moving, and 120,697 loose cells at 620. Completion-to-first-draw p95 was 27.4 → 26.0 ms and 26.8 → 29.7 ms. Extreme stayed near 15 ms. Shelter improved from 29.9 to 29.1 and 31.8 to 29.4. Where the serial was observable, p95 World texture lag stayed zero ticks on acid and Shelter, one on Theatre and Tower.
* Tower's 480-cell shutter came free on turn 1. The cyan beam responded on the first draw in the focused Vulkan test. The fill did not retrace until turn 93. The static, glass, smoke edge and quality checks ran separately. In the adjacent-bay control, the neighbouring lit bay lost zero of 2,464 cells, with 8,057 visits, 6,987 invalidations, one activation, no wake from sleep and damage ending at x304. The span released 10,976 cells at +1 and moved at +5. A 574-cell timber slab exchanged a peak impulse of 5,954 with the Scout. This is a direct contact check. No new grapple or controller test ran.

### Which work actually got cheaper?

Timing is a **separate** pass. The portable package includes the raw normal data in `Evidence/normal.csv`, plus `falls.csv`, both orders, post-draw and turn timestamps, 27 pairs of separate stills and the focused checks. `Trace` uses the shipping runtimes. For counters absent on Before, `Diagnostic` contains a [90865a1845](https://github.com/techrote/cybersand/commit/90865a18453dbf673bcbad8b73d8614c198dbb8f) instrumentation patch, a run with its Windows DLL `ab4edc6d7338e2778c621bddb89e294f03abcccde0f13b9225cc318bee16148a` and the corresponding After run. Both match the normal fall. The diagnostic patch applies to Before and includes the pass timers. Keep that DLL out of play and normal comparisons. These are elapsed times for one matched pair, sensitive to machine load.

| Late acid, means over 120 intervals | Instrumented Before | After |
| --- | ---: | ---: |
| Occupancy including relocation, ms | 5.177 | 4.904 |
| Of which relocation | 3.679 | 3.440 |
| Raster generation / replay | 0.634 / 0.581 | 0.636 / 0.557 |
| Material scan / destination / composition | 0.161 / 1.529 / 1.339 | 0.152 / 1.332 / 1.328 |
| Swift / Head Flow / falling growth | 0.898 / 1.521 / 0.335 | 0.918 / 1.145 / 0.349 |
| Terrain tiles checked / native rebuilds | 4,829.9 / 12.37 | 15.8 / 12.37 |
| Terrain scan / rectangle build, ms | 0.073 / 0.103 | 0.053 / 0.046 |
| Solver physics / synchronization / commit | 4.07 / 5.19 / 5.98 | 3.98 / 4.92 / 5.65 |

* One body moving used to clear a shared layer, forcing cached rasters back through it. Dense activity still warrants the full pass. In late acid partial repaint ran on 17 of 120 intervals. Mean replay count fell from 29.50 to 27.94. The current material scan under **stationary** pieces stays live. Of roughly 133,645 occupied cells per turn, 132,132 retained the same owner and 104 changed owner while covered. The symmetric difference in cover was 2,771 cells counting both additions and removals. The sweep marked 306 resident blocks per turn and reactive material under still pieces added 8.93. These count sources of work, not transitions from sleeping to awake. All five counts agree. A separate block-summary trial saved about 0.014 ms of scanning, at the cost of maintaining it across pressure and Wave writes. It was dropped.
* Wave preparation, column, flux and apply timers averaged 0.82, 0.62, 0.47 and 0.43 ms. The submerged-run shortcut avoids redundant Head Flow probes. The run did not establish enough inactive pool work to justify altering eligibility. Starting the longest wet strip first gave no dependable improvement. In a separate four then six worker comparison the same Shelter fall averaged 43.3 then 40.7 ms/turn, but worst seconds were 16.9 then 16.1 turns/s. Acid gave 39.6 then 38.1 ms/turn and worst seconds of 23.3 then 24.9. Neither justified changing defaults.
* The live solver still replaced **1,447 terrain chunks** in late acid. The list patched those slots with zero full rebuilds in the window. Install took 1.02 ms including 0.27 ms of placement. Shape reads across installation and standing verification took 1.14 ms. List maintenance took 0.015 ms. The claim timer was zero here. The sparse witness, stale witness and partial-edge regressions cover that path separately.
* Shelter turn 88 included 114,204 search visits and **134,457** finalization visits. Native discovery took 11.26 ms. Capture preparation took 7.40 ms, including 1.90 ms seeding and 4.03 ms building the contour. Debit took 4.27 ms. Forty-eight chunks were installed and verified with 3.29 ms inside terrain installation. Worker join took 16.82 ms on that turn and averaged 6.28 ms after turn 101. The immediate release remains expensive.
* In Extreme 216–241 the piece, pile, joint, model and edit means were 0.09, 0.14, 0.13, 0.40 and 2.52 ms. In 413–463 they were 0.21, 0.28, 0.01, 0.09 and 0.52 ms. The latter includes infrequent 5–9 ms edits on 458 and 459. Respective physics and commit means were 1.01 / 2.31 and 1.46 / 3.72 ms. Average worker join was under 0.1 ms in each window. Tests of earlier post-draw collection, a private single-cell witness for handback and reusing a settled admission after edits did not recover pile p99 consistently. None shipped. The pile algorithm and fracture schedule are unchanged.

### What reached the display?

In the paired diagnostic acid window, start to submit averaged 13.63 ms. The worker queued for 0.015 ms, ticked for 9.21 ms and completed 2.70 ms of post-tick work. Main began collecting 10.48 ms after submission. Collect lasted 10.41 ms including join (1.28 ms mean, 4.03 p95). Publication followed in 2.68 ms. These means **overlap** worker service. Turn listeners, presentation, render submission and Godot's post-draw signal complete the path. Summing these values with GPU timings would overstate frame time.

GPU timestamps arrive later. Across 120 distinct device reports the median lighting interval was 7.36 → 6.00 ms. Median caster, tile, directional/placed shadow, surface, gas and composition times were 0.020 / 0.410 / 1.126 / 0.368 / 0.126 / 4.535 ms before and 0.020 / 0.411 / 1.127 / 0.370 / 0.151 / 3.169 ms after. The caster is a separate viewport. The full runtime traces also showed lower median lighting at 7.33 → 5.63 ms. Foreground and haze classification paid off in composition. The old directional trace stayed in place. A reduced-bin experiment saved little and a ray-prefetch trial changed bytes. A wall shortcut changed 82 half-float pixels and was discarded. The retained static comparison was byte-equal across the three quality presets. In the Vulkan trial log, `path` names this shader. The first original on each quality establishes the reference and `class` is a discarded variant.

Acid still refreshed the caster and one placed row 120 times. In both normal orders, World / rear / pieces sent 184.2 / 2.1 / 36.8 MiB on each side. The candidate's CPU World assembly, submit and piece update averaged 0.34 / 0.15 / 0.16 ms. Shelter after 101 spent 1.11 / 0.38 / 0.01 ms. Full World updates in Theatre still moved 847–905 MiB over 480 turns, and its 706 piece updates moved 15.4 MiB. The evidence did not justify a new threshold, lowered lighting or a deferred refresh.

### Which executable produced these results?

The [code and shaders](https://github.com/techrote/cybersand/commit/a387404f1ee8736d33fbf5d28a88a7dd10a29f2a) are identical in the [packaging preflight](https://github.com/techrote/cybersand/commit/c52a8c5b285fb2e25c0f47cd4328d9da7e442c51). The first normal pair, trace and stills used the code commit. The Before-first pair used the packaging commit. Both used `capture.gd` SHA-256 `b0ded3d12b3f39aa58c96c1ac956650a52ae9385f00c11c22a5c6d0a5248f632`. The Windows native DLL built locally with LLVM-MinGW 23.1.0 and godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496` matched the [hosted build](https://github.com/techrote/cybersand/actions/runs/52422784495) byte for byte. The [selection](https://github.com/techrote/cybersand/commit/72af2f45712f8ed657380a6c55e4c5d1ef4085d1) pins Windows archive 18104411960 and Linux archive 18103504208. The [pinned application run](https://github.com/techrote/cybersand/actions/runs/52424160884) supplied Windows 18103819425 and Linux 18104812458. [Publication 95af7fa05c](https://github.com/techrote/cybersand/commit/95af7fa05cb29062c5aa849a4ce1772245c53559) installs both DLL and SO with the receipts. Linux SHA-256 is `4df5de24449a43c781e5a3ae1c297c6700212b95a2ef84da9ba2386fdc6575da`. The three Windows native hashes, engine, Rapier and helper digests are in the package's `binding.json`. The package's full source commit can include later documentation.

Run `Measure both.cmd`, then `Reverse order.cmd` with the GPU free. `Trace both.cmd` uses the same cases and `Photograph both.cmd` saves separate PNGs. Each game has a 150-second readiness guard and a 360-second capture limit. `Compare bays.cmd` and `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\evaluator.ps1 -Case span -Side Both` check locality. See [the launcher and case reference](../../tools/destruction/README.md) for the build command, deliberate cuts and the Original arm. The [material source audit](../audits/2026-12-29-destruction-source-transition.md) retains the two new World input hashes and predecessor checks.

Focused verification used g++ 13.3.0 in WSL, C++20, `-O2 -pthread -DCYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN`, with 180 seconds per binary at `72af2f4571`. Strain (220), quick liquids (46,227), admission (34,709), storage (34,376) and coordinator (637,983) passed. The portable `Evidence/Controls` directory has the native test script and output. Run `bash verify.sh` from the repository root in WSL. In the Godot project run `--headless --script res://tests/test_destruction_contacts.gd -- --desk --lighting` or `--rendering-method forward_plus --rendering-driver vulkan --script res://tests/test_light_fixtures_render.gd -- --desk --lighting --require-vulkan` with the packaged console engine. Use the Windows source binding and project selected by the launcher. These checks do not replace hosted application or hardware qualification.

## First comparison against the #1082 merge

In the original two-build evaluator, extract the Windows folder and run **Measure both.cmd**. It uses the same engine for each case, keeps separate profiles and writes per-frame and per-turn records to Runs. **Photograph both.cmd** takes PNGs in separate processes. The numbered pairs open the live Workbench. **Compare bays.cmd** reproduces the failure below. The [operator notes](../../tools/destruction/README.md) give case selection, quality, data fields and the source packaging command. No saved start needs a new tag or seam.

The 28 December 2026 Windows x64 comparison uses the [#1082 merge](https://github.com/techrote/cybersand/commit/b3878c35aadee8d4ba930aa3a68d120dda80390b) and [candidate ec6249f879](https://github.com/techrote/cybersand/commit/ec6249f8794d89e5a4cbad83b15c1576a11e7bd1). The candidate's compiled inputs are from [61497fb833](https://github.com/techrote/cybersand/commit/61497fb83316137ffcccd4b8f725216a2004284c). The Windows DLL built locally under WSL with LLVM-MinGW 23.1.0 and godot-cpp 101ae38034 matches the [hosted producer](https://github.com/techrote/cybersand/actions/runs/52410013204) byte for byte.

| Input | SHA-256 |
| --- | --- |
| Merged native DLL | `5fd2ae2740c85ccf626e0fc5ac840ac4d43cf9ee260a8b33d199a6fdcf98f79c` |
| Candidate native DLL | `3f31f3e5b53a61b8e721e04a049fd0fad26f11d048d7d061ae82a0d5d93bc058` |
| Godot 4.7 stable 5b4e0cb0f | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Rapier2D 0.35.2 | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |

## What failed across the deck?

The [fixture](../../godot/tests/test_workbench_destruction_bays.gd) places a 596 × 8 deck over three posts, with Water and two mounted lamps. The cut takes x 80–95 and y 196–205 at completed turn 61. At the first overload the old rule could break a beam and the pier carrying its load together. The next answer then saw a genuinely unsupported east side. Neither an already detached sleeper nor acid was needed to start the chain. The new [strength rule](breakable-worlds.md#how-is-it-decided-what-gives) lets a stronger section shed the failing span's load first.

| 1600 × 900 Balanced, through 90 turns after cut | Merge | Candidate |
| --- | ---: | ---: |
| Discovery cell visits / invalidations | 14,242 / 9,121 | 8,057 / 6,987 |
| Peak eligible / pending at completed turns | 21 / 73 | 0 / 0 |
| Bodies created / sleeping-to-awake transitions | 2 / 0 | 1 / 0 |
| Broken faces / rightmost missing deck x | 30 / 616 | 1 / 304 |
| East cells lost out of 2,464 | 1,992 | 0 |
| First failure / body / vertical motion over half a cell | +9 / +10 / +14 | +9 / +9 / +14 |

These are Workbench turn observations. A zero pending count does not exclude work entirely within a turn. At turn 107 the previous east floor tips away and its lamp goes dark. The new east deck stays continuous and the warm cone remains. Cutting all three posts releases a single 10,976-cell body at +1 with motion at +5. A weak shared pier can still fail. The [native support and outline contract](../architecture/objectshard-under-collapse.md#how-does-a-local-cut-find-real-support) describes the reuse boundaries.

## What does the player still touch?

The [direct test](../../godot/tests/test_destruction_contacts.gd) released timber over a Scout in its actual shared Rapier space. A hole changed mass without replacing the body or its contact shape. At turn 165 the 574-cell slab still had the same body and had exchanged a peak impulse of 5,954 in solver units. This tests contact and continued ownership. It does not certify every grapple or controller.

A separate admission experiment on intermediate DLL `bc31a3a63efeee8f7ef20b6ac27eaafd5a0daf0ab3869662627935bb8dac6d4f` counted candidates for earlier retirement. Through 620 turns there were zero eligible pieces at 12 cells or less moving under 10 cells/s, and still zero at 32 cells without the speed test, excluding pending splits and carried matter. The existing collapse preset already sheds newly detached components up to 160 cells. We kept that threshold, the authored rubble fractions, corrosion rates and body slots. Testing a wider cutoff would put usable pieces at risk.

## When does the shutter respond?

[The render test](../../godot/tests/test_light_fixtures_render.gd) tracks the projector and warm fill separately. The beam row updates on the first drawn frame and first turn after the hanger blast. The fill first needs another row at turn 93, when the slab swings into reach. On the merged native DLL with the new renderer, the 272-frame check traced 177 projector and 80 fill rows versus 544 under the old rule. Blue behind the shutter rose from 0.129 to 0.316. An offscreen obstruction brought it to 0.121. Removing and restoring an unshadowed mount took blue from 0.378 to 0.128 and back. [Fixture invalidation](materials-reactions-light.md#which-shadow-rows-change) keeps a lamp's appearance, mount and ray map separate.

## Which seconds were slow?

Main used a TITAN RTX, driver 32.0.15.8180, Vulkan Forward+, Balanced, Wave Flow, seed 1082, six worker capacity and normal presentation at 1920 × 1080. Setup has a 150 s guard and the run a 360 s guard. The [capture script](../../tools/destruction/capture.gd) uses the original two 16,270 and 16,946 cell fills. The whole map exceeds the existing lighting limit. The live view at 2600,445 covers 1460 × 882 cells. It includes the eastern dome and its lower floors. Last City uses 128 slots. Theatre uses 48 and its own joint model. **DevRig GTX 1650 SUPER results are pending.** The [earlier measurements](materials-reactions-light.md#last-city-5-acid-cascade) used different builds and falls.

The same start can produce different wreckage after a fracture. Frame intervals are measured at draw completion. The slowest 30 gives the first turn and mean milliseconds per turn over the following 30. Worst second uses each full one-second span rounded up to a completed turn. The controls use the first completed turn through the named endpoint. No picture readback or detailed ledger runs inside those measurements.

The first four cases end at turn 620. Dry runs through 360 after removing
2,838 cells across x 3150–3659, y 970–979. Shutter runs to 160. Twist and
Extreme run to 480 at fall 0. Commands are in the [operator notes](../../tools/destruction/README.md).

| Case | ms/turn | Frame p95 / p99 (ms) | Worst second (turns/s) | Slowest 30 (start, ms/turn) | Bodies at end |
| --- | ---: | ---: | ---: | ---: | ---: |
| wide merge | 65.2 | 90.5 / 110.1 | 12.4 | 585, 75.6 | 109 |
| wide candidate | 41.7 | 53.8 / 66.8 | 21.3 | 590, 46.5 | 99 |
| acid merge | 63.9 | 96.6 / 104.3 | 13.5 | 589, 72.2 | 109 |
| acid candidate | 40.4 | 52.0 / 62.5 | 22.8 | 590, 44.1 | 99 |
| dense merge | 63.8 | 91.3 / 98.0 | 12.5 | 585, 73.6 | 109 |
| dense candidate | 40.8 | 52.7 / 62.3 | 22.5 | 590, 43.6 | 99 |
| water merge | 16.7 | 18.7 / 19.9 | 59.6 | 563, 16.9 | 0 |
| water candidate | 16.7 | 18.0 / 18.2 | 59.9 | 542, 16.7 | 0 |
| dry merge | 25.0 | 35.7 / 48.8 | 34.1 | 178, 29.8 | 67 |
| dry candidate | 22.1 | 32.1 / 40.1 | 39.7 | 169, 25.6 | 64 |
| shutter merge | 16.9 | 18.0 / 46.0 | 57.5 | 1, 18.0 | 1 |
| shutter candidate | 17.0 | 18.1 / 48.9 | 57.3 | 1, 18.2 | 1 |
| theatre merge | 16.7 | 21.9 / 26.6 | 56.7 | 331, 18.3 | 39 |
| theatre candidate | 16.7 | 18.3 / 20.0 | 58.9 | 421, 17.1 | 39 |
| extreme merge | 17.3 | 22.4 / 24.8 | 50.7 | 273, 20.4 | 44 |
| extreme candidate | 19.0 | 24.9 / 29.7 | 44.2 | 433, 23.1 | 45 |

Lit acidfall released its first body at turn 94 in both cases. The candidate
carried 120,697 loose structural cells at 620 against 144,505 in the merge.
Peak piece size rose from 19,434 to 19,961. Dry released at turn 1, with
104,130 loose cells versus 90,073 at 360. Neither comparison proves equal
debris or a cost per body. Water never released a piece.

For the 120 late intervals in the live view, World submissions fell from
480 to 184 MiB and rear plane submissions from 352 to 2.1 MiB. The old
two-byte rear layers sent a whole 16 MiB plane for a small tear. The
candidate sent 2,044 piece textures (36.8 MiB) against 1,969 previously.
Every moving frame still needed the shared silhouette. The sky key renewed
120 times under acid and zero times in late Water. The 12-lamp variant went
from 2,880 rows to 1,338. Fewer rows alone did little for shutter frame
tails. There is no claim that lighting makes the whole-map fallback faster.

Twist first let go at turn 157. Both reached 39 loose bodies with the
same largest slab (2,970 cells) and four of 22 modules still held at 480.
Extreme also began at 157. It reached 47 bodies versus 44 and lost all
modules instead of retaining two. Its tail **regressed** in this comparison.
The candidate is still well below 60 turns/s in the late Last City fall.

## Which costs moved on the same fall?

The first series ran the two arms separately. Background CPU work and shader
warmup can affect these numbers. A second normal run used the paired
evaluator for acid and the same capture script for Extreme. Both the
lit acidfall improvement and the Extreme slowdown repeated. The two runs
give a sense of the variation on this machine.

| Case | ms/turn | Frame p95 / p99 (ms) | Worst second (turns/s) | Slowest 30 (start, ms/turn) |
| --- | ---: | ---: | ---: | ---: |
| Lit acid merge | 51.7 | 73.2 / 76.5 | 16.8 | 585, 58.4 |
| Lit acid candidate | 35.8 | 43.3 / 48.9 | 26.4 | 590, 37.5 |
| Extreme merge | 16.7 | 20.0 / 24.0 | 57.7 | 280, 17.9 |
| Extreme candidate | 17.2 | 22.0 / 25.0 | 49.1 | 413, 21.7 |

On 28–29 December the following separate probes used the same camera, worker
settings and inputs as the series. The render comparison froze the code for
physics at ec6249f879 and used either its renderer or the seven changed
render scripts and shaders from the merge. The recorded loose counts, moving
counts, cells, largest slab and failure counts agreed at every turn. This
comparison covers the renderer as a group.

* On the 12-light fall the original renderer took 37.9 ms/turn and the
  candidate 37.1. Frame p95 went from 47.3 to 51.2 ms. In reverse order,
  logging the existing GPU timestamps, the original took 37.2 and the
  candidate 35.9, with p95 of 46.0 and 48.0. Median GPU lighting time
  dropped from 8.18 to 6.90 ms and median CPU World submission time from
  0.86 to 0.44. These can overlap. There is no isolated p95 win here.
* In the full candidate's Tower XL check, the projector updated 176 times
  and the fill 80 in 271 frames. The first changed rows were again at
  turns 1 and 93. The sampled colours for the opened beam, offscreen
  obstruction and missing mount agreed with the earlier test. Replacing
  one quality atlas refreshed both rows once. A missing mount darkens the
  light immediately. A shadowed fixture can still refresh its stored ray
  map when its cone changes while dark.
* Forcing the ordinary full synchronization snapshot in the otherwise
  unchanged candidate produced the same recorded physical counts through
  620. The full and pending-only paths took 38.3 and 37.9 ms/turn, with
  p95 of 48.6 and 49.1. Fewer copied records cannot explain the whole win.
* In a separate late acid ledger, synchronization averaged 10.76 and 4.83
  ms/turn, the solver segment 4.73 and 3.64, and publication 3.70 and
  2.35. There were 2,095 and 1,447 terrain chunk replacements, and 239
  and 145 main-thread survey steps. Of 533 changed exact covers on the
  candidate, 140 had unchanged outlines. The other 393 took the replacement
  path. These counters describe the two different falls.
* Native samples at 500 and 620 put inclusive occupancy at 6.47 and
  4.38 ms/turn. The nested relocation work took 4.48 and 2.98, including
  scanning and composition. It probed 11.31 and 6.93 million cells in the
  window. Chemistry took 1.39 and 0.75, discovery 0.41 and 0.28 and contact
  capture 0.71 and 0.73. The candidate still samples about 134,000 mask
  cells a turn. Identical poses alone cannot prove that liquid under a
  slab has stayed the same.

At turn 615, the eastern dome in the new fall has tilted panels and acid
pools lodged higher up. In the merge, the central shaft has opened further.
Both still have large broken floors, falling trusses and bright liquid.
The late native shed count is 2,915 source cells against 8,221. This
counts cells sent through the existing rubble rule, before its survival
fraction. It does not count pixels or all visible debris. No additional
retirement rule shipped.

The first recorded difference in Extreme is one loose cell at 216. The
west stands and the tie between the two base floors take strikes at 239
and 242. Both base floors release at 242 with no wait. Theatre estimates
impacts from speed changes and overlapping bounds. The exact contact
that first changed the fall is unknown. At 433–463 the new fall carried
about 2,485 more cells and 2.4 more bodies on average. On the instrumented
run commit time grew from 2.35 to 3.27 ms and the solver from 1.04 to 1.32.
Applying tiled uploads down to 524,288 cells saved bytes but left the
worst second near 49 turns/s. That experimental run also logged a transform
update during shutdown. We kept the production threshold and fixed the
capture to pause before quitting. The ordinary interactive preset is unchanged.

## How do I check the candidate?

The direct Windows checks used the engine and native hashes above. With the
candidate project as the working directory, use Godot with `--headless
--script res://tests/NAME.gd` for `test_destruction_contacts` (18 checks),
`test_light_fixtures` (199), `test_workbench_destruction_bays` (add
`-- --span` for the other intervention) and `test_workbench_collapse_theatre`.
The Theatre test now completes an outstanding turn before reading native
ledgers. It had read an empty dictionary on Vulkan. The corrected 36 checks
passed headless and on Vulkan, including cell conservation and the repeat fall.
For `test_light_fixtures_render` and `test_workbench_lit_start`, replace
`--headless` with `--rendering-method forward_plus --rendering-driver vulkan`
and append `-- --desk --lighting --require-vulkan`. The lit start test passed
53 checks, including both texture histories and alpha preservation.

Native coordinator, storage, outline, admission and strain regressions passed
locally. The merged coordinator suite had three stale expectations. It now
checks the earlier material prefix as well as the full catalogue and uses the
spent-flame smoke lifetime. The corresponding material rules are unchanged.
The supported 400-cell test crossed six chunk boundaries in 845 visits,
then found the whole loose part on losing its remaining post.

The measured runtime and scripts remain those of ec6249f879. The [application
qualification](https://github.com/techrote/cybersand/actions/runs/52411900596)
uses [46d94fcbc8](https://github.com/techrote/cybersand/commit/46d94fcbc84d1afd7a010deb7b7ec1de7d497e8b).
The [published pair](https://github.com/techrote/cybersand/commit/92d425f8ae10d43cd1980b8a6d1933bbc1de5b6b)
was verified on 29 December against the original Windows and Linux
application archives (18099389905 and 18100087502). The Linux native
SHA-256 is `6a08bfb4a74e524c519fb81b793d292c3b4aba9698f46d14d93a9ab78b7bdfa3`.
Later evidence, evaluator and test changes are outside the application
measurements. The portable package records its exact project revisions and
hashes in binding.json.
