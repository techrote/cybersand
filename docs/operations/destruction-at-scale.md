---
title: Destruction at Scale
document-kind: guide
status: Current
scope: Windows Vulkan comparisons for PRs 1083, 1084 and 1088, December 2026. TITAN RTX and GTX 1650 SUPER measurements, capture recipe and limits
canonical-for: [destruction-scale-evaluator, adjacent-bay-evidence, acidfall-scale-comparison]
last-reviewed: 2026-12-29
related-documents: [breakable-worlds.md, materials-reactions-light.md, collapse-theatre.md, ../architecture/objectshard-under-collapse.md]
---

# Destruction at Scale

## Structures & Mechanics · Windows Vulkan on 29 December 2026

[Glasshouse](breakable-worlds.md#how-do-i-repeat-the-glasshouse-matched-drop)
uses a separate [two-build package](../../tools/destruction/GLASSHOUSE.md).
Run `python tools/destruction/package.py OUT C:/Godot47 --structures`
on the published checkout. For the local comparison, add
`--revision 37ea90698e --dll PATH_TO_MATCHING_DLL`.
Runs contain the source and runtime binding, raw turns, releases, events,
summaries and comparison verdicts. The harness allows 360 seconds per
timed scene. Photographs and the extra ledger are separate runs.

The paired Main run used Godot 4.7 stable, Windows x64, TITAN RTX, Vulkan
Forward+, 1920 × 1080, balanced, lighting on, workers Auto (6), the existing
comparison transport and capture SHA-256
`17c9ff66315a92906e732f15ed88746485b0434dd153277f20bf5454fa538282`.
Before is merged #1084 at `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`,
native `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
After is `37ea90698e8b8d67f5fb750535c45a82f35f99e2`, local LLVM-MinGW
native `9cfa34e56bdf7006bccf84d5ab30b9df758dbbe0dcf398bd32af243f3835b099`.
Both use Rapier
`8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`.
The A/B ZIP SHA-256 is
`70c4048630fb8b1e9e4decf2c9073e2ecb0eddd7a9035c5e805868d59f4c74bc`.
Later Lab source selection and packaging edits are outside this measurement.

| Main, ordinary measurement | Frame p95 / p99 ms | Worst second turns/s @ first turn | Slowest 30 mean ms/turn @ first turn | Completion to draw p95 ms |
| --- | --- | --- | --- | --- |
| Shelter XL | 42.81 / 57.04 → 40.74 / 54.08 | 21.15 @ 206 → 22.73 @ 201 | 46.13 @ 202 → 43.04 @ 202 | 32.36 → 30.64 |
| Extreme | 19.22 / 22.03 → 19.27 / 22.56 | 57.01 @ 306 → 57.72 @ 308 | 18.00 @ 320 → 17.68 @ 339 | 14.22 → 14.24 |

Run order was Before then After. The instrumented reverse order also
matched destruction, but Shelter p95/p99 was 39.63/49.39 → 40.66/55.55 ms
and its worst second was 21.82 → 20.58 turns/s. Extreme recorded
18.87/21.44 → 19.50/21.62 ms and 58.44 → 58.70 turns/s. These single
pairs show variability. They do not establish a repeatable frame-rate gain.

### What did locality save?

The initial baseline showed a lot of repeated occupancy work. An unchanged
comparison has no new wake. Cover differences and sweep samples count
reasons for work and may revisit a block. They cannot be added up to
obtain unique awake cells. In both matched traces the following totals
include the initial census and were identical across builds.

| Scene | Cells visited in discovery | Unchanged mask comparisons | Cover / sweep / contact | Terrain / batch geometry rebuilds | Releases / peak bodies |
| --- | ---: | ---: | ---: | ---: | ---: |
| Shelter | 4,586,890 | 71,806,049 | 2,296,882 / 145,464 / 0 | 2,408 / 0 | 61 / 61 |
| Extreme | 254,549 | 12,516,604 | 1,305,544 / 40,719 / 3,166 | 3,406 / 42 | 62 / 47 |

Subtracting the turn 1 samples leaves 1,663,677 discovery visits and
594 terrain rebuilds in Shelter, 122,010 and 3,225 in Extreme. Peak
moving bodies were 54 and 45 respectively. The renderer replayed 2,593
and 2,242 rasters. These workloads matched in each pair.

The [input filter](../architecture/objectshard-under-collapse.md#which-changes-require-fresh-strain-input)
reduced actual Shelter strength block reads from 2,332,269 to 454,308
(80.5%). The merged library lacks that counter. The reference here is a
separate diagnostic replay of `05ad706070` with both `journal.take_load`
guards on `strain_.touch` in `answer_strain` made unconditional. Its
Windows DLL was `d62a315a7b5da3de57fddf0e4be8b97f832cb7be3507611f4c12dd4a4954362b`.
Excluding initialisation, reads went from 2,216,493 to 338,532 over
the 40 subsequent graph builds. Including initialisation, both performed
41 graph builds, matched every census and release, and left
313,969 loose cells including a 60,901-cell hero. The first ordinary
fracture and release arrived on turn 10. The final Breakable count was
455 in both. Before the bulk Water fix, `a50b26affe` and `05ad706070`
diverged at turn 38 and ended with 63 bodies. Those timings are excluded.
The Wave merge now marks the affected load rectangle after a transition.
Water mass, transport and corrosion rules are unchanged.

Shelter remained expensive. In the paired traces from turn 1, occupancy took
1,674 → 1,656 ms including 1,312 → 1,294 ms of relocation. Wave columns
took 1,737 → 1,737 ms. Discovery took 84 → 99 ms. Extreme used
790 → 813 ms of occupancy including 561 → 578 ms of relocation.
These are cumulative, overlapping scopes. Extreme runs the Theatre's
intentional cascade and uses zero ordinary strain block reads. Both runs
released L1 at 157, the bridge at 170, the crown and upper right at 187,
R3 through R1 at 197 and both bottom floors at 242. Each comparison
matched every event, release and census over 280 or 480 turns.

The long-span control released all 10,976 cells on the first turn and
moved on turn 5. In the six-bay district the first fracture released
6,840 cells on turn 9 with motion on turn 14. No independent neighbour
was lost. These are the established interventions at turn 61, with the
ordinary lighting and no authored seams required.

### Did DevRig run faster?

On 29 December the same two builds ran on Windows x64, GTX 1650 SUPER,
Vulkan 1.4.351 Forward+, 1920 × 1061, balanced lighting and six workers
on Auto. The normal run used Before then After. Trace used the opposite
order with the ledger enabled. Each cell reports Before → After.

| DevRig, merged → candidate | Frame p95 / p99 ms | Worst second turns/s @ turn | Slowest 30 mean ms/turn @ turn |
| --- | --- | --- | --- |
| Shelter XL | 65.14 / 79.76 → 66.93 / 75.79 | 12.81 @ 92 → 12.40 @ 213 | 73.86 @ 212 → 75.18 @ 212 |
| Extreme | 36.56 / 44.34 → 36.71 / 43.28 | 31.35 @ 303 → 31.94 @ 318 | 32.01 @ 309 → 31.63 @ 320 |
| Shelter XL, reverse trace | 68.44 / 79.57 → 66.67 / 85.01 | 12.20 @ 215 → 12.51 @ 184 | 76.09 @ 202 → 74.14 @ 203 |
| Extreme, reverse trace | 34.54 / 40.84 → 36.24 / 44.51 | 33.29 @ 320 → 31.87 @ 309 | 30.39 @ 320 → 31.38 @ 309 |

Both orders matched on every census, release, floor turn and simulation
event. At each sample the two builds agreed on discovery visits, wake
reasons, terrain and batch rebuilds, fragments and raster replays. Totals
match the table above. The candidate recorded 454,308 strength reads and
41 graph builds in Shelter. The cost of the 61 releases still includes
moving up to 54 bodies. From turn 1, relocation took 2,473 → 2,387 ms,
Wave columns 2,960 → 3,013 ms and discovery 152 → 188 ms. Extreme
relocation took 1,011 → 1,030 ms. These cumulative scopes overlap.
Lower ordinary p99 on both maps reversed in the traces. This evidence
supports a reduction in repeated reads with no clear frame-rate win.

The returned Runs ZIP has SHA-256
`bf759c2de849e64f60d11d9e98d95949395bf8cc092e72b5bcf1ffd220f54f59`.
Its original receipt has only 63 digits for the source archive.
Hashing both copies of the evaluator ZIP gave the full A/B digest above.
All four binding files agreed with the package.

### Which binaries ran the proof?

The [native producer](https://github.com/techrote/cybersand/actions/runs/52611888763)
at 37ea90698e produced the measured Windows DLL byte for byte. The two
[application jobs](https://github.com/techrote/cybersand/actions/runs/52613826502)
passed on `107250d91a316a91f58befd5278361e47c5a4704`. The [publication](https://github.com/techrote/cybersand/commit/652578d116fd2fb41b4632a277edbd6470e751e4)
uses verified application archives 18184883963 (Windows) and 18183219701
(Linux). Linux native SHA-256 is
`386ad6d391a3af13c737fff847e40e68c5fd406a6bc1697fbc0a8b865b1d85fd`.
The separate Windows retained-Water job on that dispatch failed after
the Workbench opened. Its initial submerged Barrel readiness check
expired before the two draw probes. The log does not isolate which
part of readiness was missing. The original checks and limits remain.
The Godot regression launcher now supplies Glasshouse's map and pilot
options for its full headless interaction test. The visual proof still
uses Windows Vulkan.

### Why was the first Linux library replaced?

The [first full Linux gate](https://github.com/techrote/cybersand/actions/runs/52618841077/job/162827841886)
on `f64c14d255` rejected the initial library at the ABI check. The
Windows shards passed. On Linux, `objdump -T` and `objdump -d` found
one call to `_M_replace_cold` (GLIBCXX 3.4.31) in the new join parser.
Constructing the owned ID string from the same UTF-8 bytes avoids the
pointer assignment overload while retaining the 3.4.30 requirement.
The earlier package and timing records above describe the measured
build before this parser change. No solver or rendering inputs changed.

The [replacement build](https://github.com/techrote/cybersand/actions/runs/52628175238)
at `4a45d2381a54532edbcf67304cd76afaf795ad81` produced Windows
`4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`
and Linux
`132a5d154c14fccf8d9a7a8dab6a7d6d2bb860680dfa7262e37aacc854de7201`.
On 29 December, running `bash tools/check_linux_runtime_floor.sh` under
WSL against that staged Linux library and the pinned Rapier library
passed with GLIBC 2.34, GLIBCXX 3.4.30 and CXXABI 1.3.9.

## Busy Worlds · How do I compare the builds?

Use **Measure both.cmd** and **Reverse order.cmd** on a local extraction.
**Before** is [Pass II with corrected tests](https://github.com/techrote/cybersand/commit/2e2cc89f35371a486583f8d1937e369a65b2b763).
**After** is Busy Worlds. The [operator guide](../../tools/destruction/README.md)
specifies all seven starts. Keep pictures and detailed timing separate.
A mismatched census, release list, authored event, floor timing or wet
control excludes both samples from the comparative CSV files.
Use **Busy vs candidate.cmd** or **Busy reverse.cmd** to substitute
the initial draft as the reference. **Flood.cmd** compares the more
intense spillway with Pass II. Extraction does not require a checkout.
The archive retains the [original #1082 merge](https://github.com/techrote/cybersand/commit/b3878c35aadee8d4ba930aa3a68d120dda80390b).

### Stack corrections · 29 December 2026

The [corrected application](https://github.com/techrote/cybersand/commit/b7c2ba7856319dfcbc48dfa77d3501a9c69be1ca)
contains [the parent correction](https://github.com/techrote/cybersand/commit/2e2cc89f35371a486583f8d1937e369a65b2b763)
and the prior [Busy Worlds draft](https://github.com/techrote/cybersand/commit/d34dc19a527de078a543dc557553123fec191311).
See [Pass II regression checks](#pass-ii-regression-checks--29-december-2026)
for both refused-discovery and paused-read observations. The corrected
child also passed 194 destruction-tool, 218 representation-policy and
697 palette checks on Windows and Linux using Godot 4.7 stable.
Native and Rapier binaries are unchanged.

#### Why did the ordinary and cold Windows checks time out?

[Run 52445665936](https://github.com/techrote/cybersand/actions/runs/52445665936)
delivered archive `18114168589`, SHA-256
`1081795c3729b198affb49c09eff94303974ccf300a6bfac279e8ca1d338236b`.
The independent [archive review](https://github.com/techrote/cybersand/actions/runs/52445665936/artifacts/18115300823)
verified it. Ordinary Workbench launched and submitted its installed
world at 9.267 s. The draw returned at 73.369 s of engine time. The
90 s limit includes import and the wrapper. No READY or close request
arrived before cleanup. In the separate [cold extraction](https://github.com/techrote/cybersand/actions/runs/52445665936/artifacts/18114007958)
both short and spaced paths reached submission (13.772 and 13.378 s)
without returning the draw before timeout. Neither sent WM_CLOSE.
Physics Workshop closed normally in 26.734 s.

On Main the actual delivered launcher passed on NVIDIA OpenGL. Forcing
ANGLE with the same Windows runtime reproduced a 66.102 s first draw
in a separate scene diagnostic. The former byte-ID classifier rejected
RGBA8 and ANGLE compiled the full palette for an empty Workbench.
[The opening proof](../systems/material-appearance-and-rendering.md#exact-material-domain-construction-experiment)
now checks both complete, immutable uploads. All-zero content permits the
existing shader with five families absent (mask 31). Subsequent edits
can still pay for the full program. The READY and shutdown tests,
window selection, command files and deadlines were left intact.

| Main, fresh extraction and disposable profile | Total seconds | First world draw, seconds |
| --- | --- | --- |
| Delivered ordinary, NVIDIA OpenGL | 47.041 | 8.167 |
| Corrected ordinary, NVIDIA OpenGL | 40.811 | 7.685 |
| Original ordinary, ANGLE control | 89.722 | 52.957 |
| Corrected ordinary, ANGLE | 58.919 | 23.750 |
| Corrected cold, short path, ANGLE | 56.218 | 22.689 |
| Corrected cold, spaced path, ANGLE | 55.279 | 21.556 |

All rows used the actual owner command and waited for the installed
world. One WM_CLOSE reached the engine window and the process tree
joined with exit 0. The local corrected ZIP overlaid only the two
changed application scripts on the verified delivery, with updated
inventory hashes. ANGLE controls also selected `opengl3_angle` in
the disposable project. Main used a TITAN RTX. Hosted Microsoft Basic
Render Driver verification remains separate. A rerun of the original
job would still use the failing source.

#### What proves that large Workbench maps actually use sparse Vulkan uploads?

The earlier evaluator set `CYBERSAND_MATERIAL_PUBLICATION=blit`.
Without that override, the older build selected full uploads on
Tower XL because a vapour ownership check claimed a format its proof
cannot read. The corrected [selection](../../godot/scripts/main.gd)
keeps forced full history and enables the default span path for
eligible large RGBA8 Vulkan Workbench maps.

Run **Verify Vulkan history.cmd** in the corrected package, or run
`python tools/material_render/gate.py OUT 11` with the player and engine
configured as in the [Vulkan gate](../../.github/workflows/material-lighting-vulkan.yml).
On Windows TITAN RTX Vulkan 1.4.312 and Linux llvmpipe Vulkan 1.4.318,
[the test](../../godot/tests/verify_sparse_material_history.gd) observed
`auto` and `spans` at 4096 × 2048. All 14 current/previous GPU images
matched the independent CPU history byte for byte, including the high
material byte and vacated alpha. After priming, a three-cell edit crossed
a tile boundary (400 bytes), a 2048 × 640 edit used tiles (5,504,016),
and the next erase still used tiles (33,570,816) to refresh the older
slot. The last two erases resumed spans (796 and 664). The conservative
extra tile work remains. The unforced shutter check renewed 176 beam
rows on turn and frame one. The 80 fill rows first changed on turn 93.

#### Which timings still apply?

The paired results below remain credited to d27811353e and 122e011916.
The original Windows evaluator has SHA-256
`c6200a99e5711bf81ee4a919d913062b3dfc161def0d846e1b511bf93e7143b9`.
The timed starts already requested the measured Vulkan publisher. The
new unconfigured selection and ANGLE opening check do not alter those
runs' dispatch, physics, water, lighting or chemistry. The current
delivery carries the raw receipts and pictures separately from the new
correctness checks. Main's late acidfall p99 loss remains open.

### Retained Busy Worlds performance · Windows Vulkan · 29 December 2026

**Pass II** is d27811353e. **After** uses the [measured application and native source](https://github.com/techrote/cybersand/commit/122e011916072f9d6ba2db3342da888a02a69f45).
The [active water](../audits/2026-12-29-active-water-source-transition.md)
and [cold surface](../audits/2026-12-29-cold-surfaces-source-transition.md)
audits preserve the catalogue ancestry through both changes. The later
idle-wall test correction changes no runtime inputs.

| Windows component | SHA-256 |
| --- | --- |
| Pass II native | `53ee04592f692f77a9585cf5e5e679c113c4f4706798158788455d83c29b27ea` |
| Candidate native | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |
| Rapier 2D | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |
| Godot 4.7 stable console | `d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c` |
| Shared capture | `17c9ff66315a92906e732f15ed88746485b0434dd153277f20bf5454fa538282` |
| Measurement ZIP at 122e011916 | `2d94bf678e4cf435ef5b3a8db0aa206ac3a29d3e100bd18dce9a1f4311e691cb` |

Run `evaluator.ps1 -Side Both -Case scale` and repeat with `-Reverse`.
For detailed costs add `-Ledger` on its own, and for paired moments use
`-Pictures` separately. Setup and play guards are 150 and 360 seconds.
Official Godot revision `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`,
seed 1082, Vulkan Forward+ Balanced, six automatic workers.
Do not pool devices, instrumented runs or screenshots.

The [producer at a43bcb1d27](https://github.com/techrote/cybersand/commit/a43bcb1d2786d37a89ea2bacbf6859a4439660e1)
built both platforms in [run 52443948541](https://github.com/techrote/cybersand/actions/runs/52443948541).
The Windows payload matches the locally measured DLL byte for byte.
Linux SHA-256 was `fa9bcd6943deac68f1bd4d841b7ae334dba58ccd459038dec5f2b771ca666828`.
[Selection d07dbd6656](https://github.com/techrote/cybersand/commit/d07dbd66562f9b02e5dbcd68230ac689ac83b311)
has manifest SHA-256 `d276c9316e4e8775fc36ef3f5dd596633023f8cfd3e716e80926eecc21a0f4bf`.
The [application evidence](https://github.com/techrote/cybersand/actions/runs/52445665936)
is bound in [runtime commit 1783b6384f](https://github.com/techrote/cybersand/commit/1783b6384f681cd0a8f9b54d4a468ba8e38973b5).
Gameplay results below are Windows measurements.

#### Main · Ryzen 5 5600X, TITAN RTX 32.0.15.8180, 1920 × 1080

Normal runs `20261229-035115-26732` and `20261229-035635-47308`.
All 14 pairs matched. Pictures from `20261229-040730-40088` are separate.

Each row reads Before → After. A ran Before first. B ran After first.
Frame and completion-to-draw percentiles use milliseconds. The worst
second gives completed turns/s and the starting turn. Fresh / repeat
counts refer to overlay publications. The last column gives the worst
new-body frame and its turn, which can differ from the header or floor
release. For acid and water, late means 500–620. Whole means the full show.

| Scene and order | Frame p95 / p99 | Worst second @ turn | Fresh / repeat | Draw p95 | Worst release @ turn |
| --- | --- | --- | --- | --- | --- |
| Shelter A | 45.5 / 56.7 → 41.8 / 52.3 | 19.2 @ 216 → 20.9 @ 209 | 280 / 201 → 280 / 88 | 32.0 → 29.9 | 72.7 @ 88 → 58.6 @ 218 |
| Shelter B | 42.3 / 51.2 → 40.3 / 50.5 | 21.2 @ 209 → 21.5 @ 217 | 280 / 140 → 280 / 104 | 28.8 → 28.7 | 71.0 @ 88 → 65.4 @ 88 |
| Extreme A | 21.2 / 24.1 → 18.7 / 21.5 | 52.8 @ 320 → 58.5 @ 274 | 480 / 1 → 480 / 1 | 15.2 → 15.0 | 27.8 @ 348 → 22.1 @ 229 |
| Extreme B | 20.5 / 23.3 → 19.3 / 21.8 | 57.2 @ 320 → 58.3 @ 274 | 480 / 1 → 480 / 1 | 14.9 → 15.1 | 24.2 @ 406 → 22.1 @ 322 |
| Acid late A | 44.0 / 52.2 → 46.2 / 55.0 | 25.8 @ 594 → 25.9 @ 594 | 121 / 0 → 121 / 0 | 25.2 → 26.1 | 63.3 @ 615 → 55.8 @ 615 |
| Acid whole A | 41.8 / 48.7 → 40.4 / 48.1 | 25.8 @ 594 → 25.9 @ 594 | 620 / 10 → 620 / 9 | 24.7 → 24.5 | 63.3 @ 615 → 55.8 @ 615 |
| Acid late B | 43.7 / 48.4 → 48.4 / 54.8 | 26.7 @ 593 → 24.5 @ 594 | 121 / 0 → 121 / 0 | 23.7 → 29.3 | 57.4 @ 615 → 57.2 @ 615 |
| Acid whole B | 39.6 / 45.2 → 43.8 / 49.7 | 26.7 @ 593 → 24.5 @ 594 | 620 / 11 → 620 / 9 | 22.9 → 27.2 | 57.4 @ 615 → 59.7 @ 474 |
| Water late A | 17.5 / 17.9 → 17.9 / 18.0 | 59.9 @ 544 → 59.8 @ 526 | 121 / 0 → 121 / 0 | 15.9 → 16.3 | – → – |
| Water whole A | 18.4 / 20.4 → 18.4 / 20.7 | 52.2 @ 1 → 54.4 @ 1 | 620 / 9 → 620 / 8 | 16.7 → 16.6 | – → – |
| Water late B | 16.9 / 17.4 → 17.1 / 17.6 | 59.8 @ 524 → 59.9 @ 533 | 121 / 0 → 121 / 0 | 15.3 → 15.3 | – → – |
| Water whole B | 17.5 / 19.6 → 17.5 / 19.4 | 51.9 @ 1 → 57.0 @ 1 | 620 / 10 → 620 / 5 | 15.8 → 15.7 | – → – |
| Spillway A | 18.3 / 18.4 → 18.4 / 18.6 | 58.4 @ 3 → 58.3 @ 2 | 360 / 4 → 360 / 4 | 17.4 → 17.4 | 13.6 @ 1 → 8.5 @ 1 |
| Spillway B | 17.4 / 17.8 → 17.4 / 17.5 | 58.9 @ 8 → 58.3 @ 2 | 360 / 3 → 360 / 4 | 16.5 → 16.5 | 14.3 @ 1 → 8.1 @ 1 |
| Flood A | 30.9 / 37.6 → 22.8 / 26.6 | 33.5 @ 80 → 44.3 @ 80 | 360 / 1 → 360 / 8 | 14.8 → 17.6 | 37.3 @ 1 → 21.3 @ 1 |
| Flood B | 32.1 / 40.4 → 22.0 / 26.2 | 30.9 @ 58 → 45.7 @ 80 | 360 / 1 → 360 / 9 | 13.6 → 16.4 | 35.6 @ 1 → 22.0 @ 1 |
| Shutter A | 17.9 / 34.7 → 17.9 / 21.7 | 57.5 @ 1 → 59.0 @ 6 | 160 / 5 → 160 / 2 | 16.9 → 17.1 | 56.8 @ 1 → 38.2 @ 1 |
| Shutter B | 16.9 / 39.2 → 16.9 / 20.8 | 57.4 @ 1 → 58.1 @ 6 | 160 / 5 → 160 / 3 | 16.1 → 16.1 | 55.2 @ 1 → 44.7 @ 1 |

Extreme windows span 216–241, 284–363 and 413–463. Shelter splits at
82–101 and 102–280. Spillway and Flood impact cover 68–145.

| Window and order | Frame p95 / p99 | Fresh / repeat | Draw p95 |
| --- | --- | --- | --- |
| Shelter after A | 44.4 / 54.0 → 41.4 / 52.3 | 179 / 193 → 179 / 84 | 33.8 → 30.8 |
| Shelter release A | 59.3 / 72.7 → 55.9 / 55.9 | 20 / 7 → 20 / 0 | 27.6 → 24.1 |
| Shelter after B | 42.0 / 51.2 → 40.2 / 49.0 | 179 / 133 → 179 / 99 | 29.6 → 30.4 |
| Shelter release B | 51.0 / 71.0 → 65.4 / 65.4 | 20 / 2 → 20 / 0 | 22.9 → 26.7 |
| Extreme before release A | 18.3 / 21.4 → 18.0 / 22.1 | 26 / 0 → 26 / 0 | 15.4 → 15.0 |
| Extreme late A | 24.1 / 27.8 → 21.1 / 22.0 | 80 / 0 → 80 / 0 | 14.6 → 13.6 |
| Extreme pile A | 21.2 / 23.5 → 18.2 / 19.6 | 51 / 0 → 51 / 0 | 13.8 → 13.8 |
| Extreme before release B | 18.7 / 21.9 → 18.1 / 21.9 | 26 / 0 → 26 / 0 | 14.5 → 14.8 |
| Extreme late B | 22.1 / 23.5 → 21.6 / 22.1 | 80 / 0 → 80 / 0 | 13.1 → 14.4 |
| Extreme pile B | 21.0 / 26.7 → 19.5 / 20.4 | 51 / 0 → 51 / 0 | 13.8 → 14.4 |
| Spillway impact A | 18.3 / 18.3 → 17.7 / 17.9 | 78 / 0 → 78 / 0 | 16.9 → 16.8 |
| Spillway impact B | 16.8 / 18.2 → 16.9 / 17.8 | 78 / 0 → 78 / 0 | 15.9 → 15.9 |
| Flood impact A | 37.6 / 40.3 → 26.4 / 31.0 | 78 / 0 → 78 / 3 | 20.3 → 19.0 |
| Flood impact B | 40.4 / 52.3 → 26.1 / 27.4 | 78 / 0 → 78 / 4 | 20.1 → 18.0 |

**Extreme.** Both first floors released at 242 without waiting. Their
frames took 20.8 → 21.0 and 20.8 → 20.3 ms. All 480 overlay publications
reached post-draw in both pairs, with one repeat in each arm. The worst
second shifted from 320 to 274. P99 improved across 284–363 and the
413–463 pile in both orders. A publication can still start an interpolation
at the previous endpoint. The largest piece did so on 38 → 13 first draws
in A and 18 → 7 in B. Post-draw is not monitor scanout.

**Shelter XL.** At turn 88 the 60,901-cell roof and a 754-cell piece
became active. The roof frame took 72.7 → 55.9 and 71.0 → 65.4 ms.
After completion the wait to that draw was 24.2 → 19.4 and 22.9 → 24.1.
The worst seconds still begin around 209–217. Existing piece interpolation
put the largest body at its previous endpoint on 144 first draws in
each run. The new body, terrain and physics are committed before display.
The measured normal runs made 26.2 → 32.2 and 28.6 → 32.1 turns/s.

**Tower XL.** The 480-cell shutter released at turn one. That frame
took 56.8 → 38.2 and 55.2 → 44.7 ms. An extra instrumented run sampled
native counters just before play to exclude setup costs. The worker
spent 40.4 → 24.1 and 42.6 → 25.6 ms on turns one and two. The owner
blocked for 36.0 → 19.5 and 27.6 → 12.0 ms within those turns. Both
arms still visited 848,556 cells in each. At turn three that fell to nine.
Wave column work alone took 6.6 → 6.1 and 8.0 → 7.0 ms, which rules out
a water-only explanation for this release.

**Flood and Spillway.** Flood improved 45.2 → 58.4 and 46.7 → 58.7 FPS
on Main. Completed turns/s rose 45.2 → 57.3 and 46.6 → 57.5. From the
previous completion to this turn’s first draw p95 fell 45.8 → 38.2 and
46.0 → 37.2 ms. The wait after completion rose about 3 ms. At the new
pace more draws used the previous material revision (one turn of lag
at p95, up from zero). The overlay still delivered all 360 turns.
The worst seconds still hit during impact. Ordinary Spillway was near
its cap. Water accounting includes airborne spray.

**Last City 5.** In the late acid window p99 rose in both orders, 52.2 →
55.0 and 48.4 → 54.8. Worst-second completed turns were flat in A and
fell in B. The Water control stayed close to 60 turns/s. A separate ordinary six-run control compared Pass II,
water plus edit witnesses (83b24bee8d), then the additional cold-surface
proof, followed by the reverse. In that same build order p99 was
46.3 / 49.3 / 45.8 and 49.2 / 51.5 / 52.3 ms. Worst-second throughput
was 26.8 / 27.0 / 27.5 and 26.8 / 27.3 / 26.4 turns/s. The cold check
did not consistently explain the loss. Retain the two adverse primary
runs and treat acid tails as unresolved.

**Where the time went.** The instrumented pass `20261229-040220-56720`
measured worker service, the owner's blocking wait, synchronization and
GPU work separately. A blocking join is inside collection. GPU passes
can overlap the worker. Summing these times would double-count work.

| Window | Worker tick | Blocked join | Owner commit | Synchronize | Occupancy |
| --- | --- | --- | --- | --- | --- |
| Shelter 88 | 19.16 → 16.24 | 14.30 → 12.11 | 0.94 → 1.03 | 22.07 → 22.32 | 3.76 → 3.96 |
| Extreme 284–363 | 5.52 → 5.24 | 0.62 → 0.38 | 3.39 → 3.33 | 1.37 → 1.42 | 3.24 → 3.18 |
| Extreme 413–463 | 5.48 → 5.46 | 0.47 → 0.08 | 3.21 → 3.21 | 1.00 → 1.03 | 2.85 → 2.82 |
| Acid 501–620 | 7.75 → 7.15 | 1.08 → 0.81 | 5.28 → 5.21 | 4.60 → 4.56 | 4.60 → 4.52 |
| Flood 41–100 | 20.30 → 11.96 | 15.74 → 2.18 | 2.85 → 2.66 | 0.13 → 0.12 | 2.75 → 2.56 |

Units are ms per turn. In Flood the Wave column phase fell 12.51 → 6.63,
flux 3.92 → 2.15 and apply 1.91 → 1.07. Head Flow rose 1.01 → 1.08.
At Shelter 88 the debit fell 4.18 → 2.41 while capture preparation
rose 7.33 → 8.09 and discovery including that work rose 10.76 → 11.71.
A faster release in normal play does not imply every stage improved.

| Window | Changed serials | World MiB | CPU patch / pack / submit per change, ms | Marked GPU total, ms |
| --- | --- | --- | --- | --- |
| Extreme 284–363 | 58 → 57 | 159.5 → 156.8 | 0.88 / 0 / 0.35 → 0.64 / 0 / 0.38 | 2.24 → 2.40 |
| Extreme 413–463 | 33 → 35 | 90.8 → 96.2 | 0.97 / 0 / 0.36 → 0.68 / 0 / 0.38 | 2.61 → 2.93 |
| Acid 501–620 | 120 → 120 | 184.2 → 120.6 | 0.63 / 0.31 / 0.12 → 0.66 / 0.25 / 0.09 | 5.47 → 5.49 |
| Flood 41–100 | 60 → 45 | 116.7 → 50.3 | 0.76 / 0.33 / 0.16 → 0.87 / 0.41 / 0.13 | 1.32 → 1.64 |

In late acidfall the caster viewport averaged 0.020 ms on both sides.
Tile, shadow, surface, gas and light passes took 0.41 / 1.12 / 0.58 / 0.15 /
3.21 → 0.41 / 1.14 / 0.58 / 0.16 / 3.20 ms. There is no GPU frame-time
claim from lower transfer volume.

#### DevRig · Ryzen 5 2600X, GTX 1650 SUPER, 1920 × 1061 actual

Dot supplied raw runs `20261229-035250-21968` and `20261229-040043-3724`.
Both used the same requested 1920 × 1080 window and the same cameras as
Main. DevRig reported a shorter client area. The receipt archive has
SHA-256 `3209a7b777f8f1ff06bec680115a9cd56a15d339c29af2a3bf0fbad24a9c82c1`.
All 14 pairs passed the game and runtime comparison. A and B use the
same conventions as the Main table. Acid and Water rows cover 500–620.

| Scene and order | Frame p95 / p99 | Worst turns/s | Fresh / repeat | Draw p95 | Key or release frame |
| --- | --- | --- | --- | --- | --- |
| Shelter A | 60.5 / 73.3 → 57.9 / 69.6 | 13.1 → 14.1 | 280 / 222 → 280 / 203 | 41.0 → 41.7 | 92.8 → 86.4 |
| Shelter B | 61.5 / 75.5 → 57.1 / 68.7 | 13.3 → 14.1 | 280 / 217 → 280 / 199 | 39.8 → 41.1 | 96.0 → 90.1 |
| Extreme A | 31.8 / 38.7 → 30.1 / 34.9 | 34.3 → 37.3 | 480 / 1 → 480 / 2 | 19.4 → 19.0 | 31.8 → 30.7 |
| Extreme B | 32.3 / 40.6 → 29.8 / 33.9 | 32.2 → 38.1 | 480 / 1 → 480 / 1 | 20.0 → 18.4 | 33.1 → 29.7 |
| Acid A | 66.3 / 76.6 → 67.1 / 72.3 | 17.3 → 17.4 | 121 / 0 → 121 / 0 | 37.7 → 37.0 | 86.2 → 78.2 |
| Acid B | 67.7 / 79.7 → 66.8 / 78.6 | 16.9 → 16.8 | 121 / 0 → 121 / 0 | 38.2 → 40.3 | 92.7 → 84.2 |
| Water A | 16.9 / 17.1 → 16.9 / 17.2 | 59.8 → 59.9 | 121 / 0 → 121 / 0 | 14.9 → 14.8 | – |
| Water B | 16.8 / 17.1 → 16.8 / 16.9 | 59.9 → 59.9 | 121 / 0 → 121 / 0 | 14.7 → 14.8 | – |
| Spillway A | 23.8 / 27.4 → 20.2 / 22.4 | 42.1 → 51.4 | 360 / 2 → 360 / 1 | 16.4 → 16.3 | 25.0 → 21.4 |
| Spillway B | 24.5 / 28.1 → 19.9 / 21.4 | 41.7 → 52.1 | 360 / 3 → 360 / 3 | 16.3 → 16.3 | 26.6 → 20.3 |
| Flood A | 52.7 / 62.3 → 37.8 / 50.3 | 19.1 → 25.3 | 360 / 1 → 360 / 1 | 23.0 → 21.1 | 63.5 → 56.5 |
| Flood B | 50.7 / 59.0 → 39.0 / 48.8 | 20.2 → 25.2 | 360 / 1 → 360 / 1 | 20.5 → 21.8 | 66.4 → 51.8 |
| Shutter A | 17.3 / 70.3 → 17.2 / 27.3 | 55.5 → 57.7 | 160 / 4 → 160 / 4 | 16.0 → 16.0 | 90.0 → 54.4 |
| Shutter B | 17.2 / 66.9 → 17.4 / 32.6 | 54.9 → 58.6 | 160 / 5 → 160 / 3 | 16.0 → 16.0 | 91.4 → 52.1 |

Extreme p99 for 284–363 fell 41.5 → 37.2 and 44.6 → 35.6 ms.
For 413–463 it fell 34.6 → 32.0 and 33.8 → 33.0. Both base floors
still released together on 242 with zero wait. Shelter post-release
p99 fell 73.3 → 65.3 and 75.4 → 68.7, with a small increase in the
whole-run wait after completion. Acidfall was mixed despite a lower
p99. Flood rose from 26.4 to 37.1 FPS and from 27.3 to 37.7 in reverse.
Completed turns/s were 26.4 → 37.0 and 27.3 → 37.7. The 68–145 impact
still cost 56.5 and 52.5 ms at p99. DevRig does **not** sustain 60 FPS
on this load. Absolute performance differed across sessions, including
the reference. Compare within each pair.

#### Main against the initial draft

The `-AgainstBusy` control uses [98c070a980](https://github.com/techrote/cybersand/commit/98c070a980d5950445de7af10e5ea04156b5b797)
as the reference. The first Extreme pair was 24.1 → 21.4 ms at p99.
A Git transfer overlapped this pair. The clean repeat gave
23.1 → 21.0 ms and 56.3 → 58.7 worst-second turns/s.
In reverse the result was 21.8 → 22.2 ms and 54.7 → 57.2 turns/s.
Keep the direct comparison separate from the repeatable result
against Pass II. Flood p99 was 30.6 → 27.8 and 31.7 → 28.8 ms.
Worst-second throughput rose 39.1 → 42.2 and 36.7 → 42.9 turns/s.
Every pair matched. The raw observations are in Evidence/AgainstBusy.

#### Which changes earned their place?

Restoring ordinary full uploads for compact views recovered Extreme’s Main p99.
The earlier controls below isolate the uploads, reading Theatre edits,
carrying water pressure through full columns and checking live colliders.
No quality, debris, body capacity, authored waits, cadence or chemistry
setting changed.

The final change uses [the existing rest tables](../../native/src/world.cpp)
for seven intact building materials. Zero wear or charge and eight quiet
neighbours are necessary. Edges, transient body coverage, hot material,
combustible neighbours, reacting pairs and observer mode keep the full
kernel. A newly written neighbour is tested on the next eligible visit.
The 24-table limit and literal fallback are unchanged.

In a separate six-worker WSL Tower XL probe, the first two active ticks
after a scripted cut and mask took 43.6 / 38.8 → 22.8 / 20.6 ms and
41.2 / 41.1 → 22.4 / 25.1 in reverse order. A verifier counted
731,621 eligible shortcuts among 848,547 visits. The seven materials
are absent in the Extreme start. There is no general late-frame claim
from this result. The native probe excludes Rapier and presentation.
A separate attempt to skip untouched dry Wave strips after mask entry
was left out. That work was much smaller than the whole tick and carried
extra proof state.

The intermediate build [83b24bee8d](https://github.com/techrote/cybersand/commit/83b24bee8dc9e06cf8c4f36965c9d8cdd2f0b320)
used Windows native `b2607f6b544e319f4c766c62d4cfe631795cfcc1e136018762f860f714745ae7`.
It kept the compact correction and included the new water code. On Main
the two Extreme p99 results were 25.0 → 23.3 and 23.5 → 22.2. On DevRig
they were 33.1 → 32.9 and 32.1 → 33.3. Flood reached 57.5 and 57.8 FPS
on Main, 41.3 and 42.0 on DevRig. Both machines retained the exact
water, release and surge witnesses. This intermediate evidence stays
separate from the final comparison.

Dot also supplied a separate headless control for **83b24bee8d** against
Pass II. All 21 pairs matched on nine EPYC vCPUs, six requested workers,
Godot 4.7 and Debian GCC 14.2.0 rebuilds. Flood mean completion intervals
fell 41.7 → 28.4, 40.4 → 29.2 and 42.3 → 31.4 ms. P95 fell on all three.
P99 rose 81.7 → 94.9 on the third. This isolates a simulation-side gain
before the cold surface change. The control cannot measure Vulkan or
post-draw. The combined receipt ZIP has SHA-256
`8bcdfa9d3e9bf4ce9c47353583cfc1c9b8014352a71c8a2d51385693534c2a5b`.

Two trials did not carry forward. Equal-payload row seeding improved a
WSL microbenchmark by 0.55 ms but raised live Shelter preparation
5.00 → 5.14 ms and lowered worst-second throughput 23.1 → 20.8.
Carrying the missed fraction of a presentation deadline forward
improved World freshness but raised Flood p99 26.9 → 29.0 and Extreme
23.3 → 25.8. The existing render timer remains in use.

#### Checks and visible controls

- Main and DevRig matched every census and ordered release in both
  orders. The 54 paired Main moments in Compare.html include the same
  large roof, long burning members in the pile, spray and downstream
  drawdown. The pictures check character and timing, not pixel identity.
  With a fixed 450 × 100 Tower camera the open beam still reaches through
  the moving shutter. In the separate Vulkan fixture test the beam’s
  176 rows changed at turn/frame one, the independent 80 fill rows at
  turn 93. Mount removal and restoration changed the direct sample.
- In the editable six-room fixture the first fracture came nine turns
  after cutting, motion after 14. Visits and finalizations each fell
  8,057 → 7,449. Zero secondary wakes, one fracture. All 50,720 cells
  and five mounts in the other rooms remained. Removing all posts from
  the control span released one 10,976-cell body at +1 with motion at +5.
  Use `-Case district` and `-Case span`.
- Run Godot 4.7 with `--path godot --headless --script res://tests/NAME.gd`.
  `test_pubpres_retained_baseline` passed 27 checks,
  `test_destruction_contacts` passed 18 and
  `test_workbench_mechanical_material` passed 461 including stale and
  fresh actions. For `test_light_fixtures_render`, `test_workbench_lit_start`
  and `test_material_deadline_main_history`, replace headless with
  `--rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1280x720 --audio-driver Dummy`
  and set `CYBERSAND_MATERIAL_PUBLICATION=full` for retained history.
  Actor/controller, grapple, rigid caps and solver contact policy are unchanged.
- WSL g++ C++20, six workers in the isolated native comparison.
  444 physical state comparisons matched, including hot, wet, moving
  obstacle and cross-chunk neighbours. The Wave Flow suite passed 39 tests.
  The material expansion suite passed 2,489 checks on both the original
  and changed surface code with the corrected [idle-wall fixture](../../native/tests/test_material_expansion.cpp).
  The previous test failed on both because it expected a fresh unsupported
  LavaCrust sample to sleep. The fixture now supplies cold crust with
  support. No material rule changed. `python tools/material_catalogue/compatibility.py --check`
  passed all 57 inputs. An additional 26 adverse controls were rejected.

### How did we isolate the original Extreme regression?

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

This section preserves the earlier launcher names and evidence. In the current evaluator Pass II is **Before**.

The second pass compares **Before** at [90865a1845](https://github.com/techrote/cybersand/commit/90865a18453dbf673bcbad8b73d8614c198dbb8f) against **After**. Use **Original** for the #1082 merge. The [native checkpoint](https://github.com/techrote/cybersand/commit/a387404f1ee8736d33fbf5d28a88a7dd10a29f2a) includes the second pass's live code and shaders. The verified Windows DLL has SHA-256 `53ee04592f692f77a9585cf5e5e679c113c4f4706798158788455d83c29b27ea`. The engine and Rapier pins in the first comparison are unchanged.

Run `Measure both.cmd` for the four main cases or `Reverse order.cmd` to run After first. Use `Trace both.cmd` separately to record worker, native, solver and GPU timings. See the [operator notes](../../tools/destruction/README.md) for the address, radius and camera of each intervention. Overlay publication and World texture serial are separate observations. The first draw using a published pair of poses can interpolate between them. A repeated draw may still move the slab. The trace ends at Godot's post-draw callback. It cannot measure monitor scanout.

### What changed in this pass?

* The [coordinator and World](../architecture/objectshard-under-collapse.md) preserve owner order in a partially repainted mask, scan current material under stationary poses and reuse chunk addresses during displacement. The old mask does not certify a dry World. Swift, Head Flow and growth have separate counters inside the World tick.
* Terrain updates consume the dirty, deferred and protected tile sets. The live solver checks changed shapes immediately. Reusing a terrain entry requires the same solver slot. A large release seeds its private inventory once and refreshes the contour at the end. The tests cover a partial edge, a claim that loses its witness and the first pressure on a hollowed block.
* In [Extreme](collapse-theatre.md) the comparison requires **L0 and R0 to release together on turn 242**. The early window ends on 241. The late pile has its own window at 413–463. A faster fall with either floor still held would fail the comparison.
* [Lighting](materials-reactions-light.md) classifies light paths and skips empty neighbourhoods in the existing passes. The shutter, moving silhouette and quality checks include smoke beyond the computed window. No preset changes are required.

## Second comparison on Main, 29 December 2026

The repeatable gain is **Shelter XL after the roof comes loose**. Extreme's pre-release p95 also improved. Across reversed runs the whole Theatre, its late pile and the late acidfall did **not** show a dependable frame or throughput gain. The original Main report preceded the DevRig receipts. The lit test on Main used a window of 1920 × 1080, Forward+ Vulkan, Balanced, TITAN RTX driver 32.0.15.8180, Ryzen 5 5600X and six World workers. Godot 4.7 stable `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` and Rapier2D 0.35.2 were common. No changes to presets, simulation pace, worker default, 128-slot Breakable or 48-slot Extreme capacity.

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

## Pass II regression checks · 29 December 2026

[Run 52427128997](https://github.com/techrote/cybersand/actions/runs/52427128997)
at [d27811353e](https://github.com/techrote/cybersand/commit/d27811353e2aeb5f4c91e14baecaa2c5e9ce5152)
reported two separate failed assertions on four shards. Windows 19 and
Linux 11 exercised a refused fresh promotion. Windows 9 and Linux 5
compared paused policy reads. Running each alone reproduced both failures
on Windows and Ubuntu 24.04 under WSL.

In these fixtures each observation takes two coordinator snapshots, one
for inventory and another for materials. Each snapshot checks the current
moving claims once per distinct 64 × 64 terrain tile. Two tiles were
occupied at the refused discovery and one at the initial paused read.
The changes below were identical in the session and lifetime metrics
within each reproduction. All times are deltas in nanoseconds.

| Reproduction | Tiles checked | Claim | Scan | Terrain | Snapshot |
| --- | --- | --- | --- | --- | --- |
| Windows, refused at tick 7 | 219 → 223 | 1,900 | 11,000 | 12,900 | 19,500 |
| Linux, refused at tick 7 | 219 → 223 | 2,110 | 9,080 | 11,190 | 18,270 |
| Windows, paused at tick 2 | 80 → 82 | 1,100 | 6,300 | 7,400 | 13,800 |
| Linux, paused at tick 2 | 80 → 82 | 1,300 | 4,530 | 5,830 | 13,210 |

Every other field matched. The shared [comparison](../../godot/tests/test_object_shard_m5_destruction_tools.gd)
checks exact tile counts from motion positions, equal monotone counter
deltas across both scopes and that claim plus scan equals the terrain
interval within snapshot time. An injected rebuild and an extra visit
must both fail. The raw observations remain complete. No runtime change.

Run Godot 4.7 stable `5b4e0cb0f` with
`--headless --path godot --script res://tests/test_object_shard_m5_destruction_tools.gd`
and repeat for [representation policy](../../godot/tests/test_object_shard_m5_representation_policy.gd)
with an isolated profile and a 120 s limit per test. With just these two
fixtures updated, 194 and 218 checks passed on each platform. Native
SHA-256 was `53ee04592f692f77a9585cf5e5e679c113c4f4706798158788455d83c29b27ea`
on Windows and `4df5de24449a43c781e5a3ae1c297c6700212b95a2ef84da9ba2386fdc6575da`
on Linux. The historical M5 reducers retain their earlier 256-material
and occupancy-ID assumptions. These Godot results do not requalify them.
