---
title: Destruction at Scale
document-kind: guide
status: Current
scope: Windows Vulkan comparison for PR 1083, December 2026. TITAN RTX measurements, DevRig capture recipe and limits
canonical-for: [destruction-scale-evaluator, adjacent-bay-evidence, acidfall-scale-comparison]
last-reviewed: 2026-12-29
related-documents: [breakable-worlds.md, materials-reactions-light.md, collapse-theatre.md, ../architecture/objectshard-under-collapse.md]
---

# Destruction at Scale

## How do I compare the builds?

The second pass compares **Before** at [90865a1845](https://github.com/techrote/cybersand/commit/90865a18453dbf673bcbad8b73d8614c198dbb8f) against **After**. Use **Original** for the #1082 merge. The [native checkpoint](https://github.com/techrote/cybersand/commit/a387404f1ee8736d33fbf5d28a88a7dd10a29f2a) includes the second pass's live code and shaders. The local Windows DLL has SHA-256 `53ee04592f692f77a9585cf5e5e679c113c4f4706798158788455d83c29b27ea`. The engine and Rapier pins in the first comparison are unchanged.

Run `Measure both.cmd` for the four main cases or `Reverse order.cmd` to run After first. Use `Trace both.cmd` separately to record worker, native, solver and GPU timings. See the [operator notes](../../tools/destruction/README.md) for the address, radius and camera of each intervention. Overlay publication and World texture serial are separate observations. The first draw using a published pair of poses can interpolate between them. A repeated draw may still move the slab. The trace ends at Godot's post-draw callback. It cannot measure monitor scanout.

### What changed in this pass?

* The [coordinator and World](../architecture/objectshard-under-collapse.md) preserve owner order in a partially repainted mask, scan current material under stationary poses and reuse chunk addresses during displacement. The old mask does not certify a dry World. Swift, Head Flow and growth have separate counters inside the World tick.
* Terrain updates consume the dirty, deferred and protected tile sets. The live solver checks changed shapes immediately. Reusing a terrain entry requires the same solver slot. A large release seeds its private inventory once and refreshes the contour at the end. The tests cover a partial edge, a claim that loses its witness and the first pressure on a hollowed block.
* In [Extreme](collapse-theatre.md) the comparison requires **L0 and R0 to release together on turn 242**. The early window ends on 241. The late pile has its own window at 413–463. A faster fall with either floor still held would fail the comparison.
* [Lighting](materials-reactions-light.md) classifies light paths and skips empty neighbourhoods in the existing passes. The shutter, moving silhouette and quality checks include smoke beyond the computed window. No preset changes are required.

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
