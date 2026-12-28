---
title: Destruction at Scale
document-kind: guide
status: Current
scope: Windows Vulkan comparison for PR 1083, December 2026. TITAN RTX measurements, DevRig capture recipe and limits
canonical-for: [destruction-scale-evaluator, adjacent-bay-evidence, acidfall-scale-comparison]
last-reviewed: 2026-12-28
related-documents: [breakable-worlds.md, materials-reactions-light.md, collapse-theatre.md, ../architecture/objectshard-under-collapse.md]
---

# Destruction at Scale

## How do I compare the builds?

Extract the Windows folder and run **Measure both.cmd**. It uses the same engine for each case, keeps separate profiles and writes per-frame and per-turn records to Runs. **Photograph both.cmd** takes PNGs in separate processes. The numbered pairs open the live Workbench. **Compare bays.cmd** reproduces the failure below. The [operator notes](../../tools/destruction/README.md) give case selection, quality, data fields and the source packaging command. No saved start needs a new tag or seam.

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
