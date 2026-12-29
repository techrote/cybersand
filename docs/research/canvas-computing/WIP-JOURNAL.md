---
title: Logic Foundry integration log
status: Current
document-kind: evidence
scope: Reproducible experiments on the Windows Workbench candidate and failed arrangements
canonical-for: [logic-foundry-worklog]
last-reviewed: 2026-12-29
related-documents: [README.md]
---

# Logic Foundry integration log

All times UTC on 29 December 2026. Branch `feat/logic-foundry` forked from
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b`. Entries below use local map,
authoring and test changes over that source. Windows x64, Godot 4.7 stable
`5b4e0cb0f`, native DLL SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
Headless measurements are native ticks with Wave Flow and the bridge default liquid policy.
Graphics are Forward+ Vulkan on NVIDIA TITAN RTX. The [guide](README.md) names the replay commands.

## 22:28 · Check the donors

Stockworks already used the right four-layer container and a real signal-triggered glass floor.
Smartlab's lit ranges illustrate isolation. Atlas N30, N31 and N34 add cut, mistimed and second-pulse controls.
Workbench liquid equipment consumes one event per link. Use the native shutter for recurrent motion.
Reviewed the [Sandustry catalogue](https://wiki.hoodedhorse.com/Sandustry/Logic)
for separate switch, button and presence controls and the
[Factorio circuit cookbook](https://wiki.factorio.com/Tutorial:Circuit_network_cookbook)
for the distinction between handling an item and reading inventory.
An Ore Pickup under a full bin reports presence for many ticks. A clock running under that level
cannot give an item count. Keep production, event history and clock counts distinct.

## 22:30 · Use a forward graph

A west-only diode and a north/west XOR can reach east and south.
Leaving the west face empty gives a vertical wire. At an intersection,
compute H XOR V, route V around the north-east and H around the south-west,
then cancel each unwanted input. The mode inverter omits the lower cancellation.
This allows two operands to feed eight carry stages, each with G and P paths.
It does not make the arrival edges simultaneous. A conventional all-gate
oscillator cannot close a loop with these ports.

## 22:33 · Failed readout

First native trial with A=93, B=78. The demo inspector did not supply a state
field outside its admitted area. Used the stored state_a field from
`inspect_pressure_cell` on the diagnostic World. This is a cell observation,
independent of pressure availability. G=76, P=19 by tick 82 but Q was stuck
at zero. Found a lamp over the descending signal at rows 336 and 366.
A separate one-cell wall also isolated the reference brine from its probe.
Split the lamp and brought brine to the face. Always check the material at
the break as well as the voltage.

## 22:34 · First complete byte

One worker, diagnostic native World, 900 ticks. At 10-tick samples observed
A=93 and B=78 by 10, G=76 by 70, P=19 by 90. Q was 139 at 260 and 171 at
270. The complementary lamps read 84 by 310. Without commissioning delays
the first and second lines were high by 380 and 570. Inserted two physical
24-cell Delay lines and Seal permissives so a transient at startup cannot
consume product before the intended low bits have arrived in this layout.
A second direct level per key lets the operator disable dispatch.

## 22:36 · First graphical run

The first Workbench test failed to parse after a local code-page conversion.
Re-encoded as UTF-8. With the 1600 by 900 viewport, actual PAINT readback
at 1802 showed 96 recovered glass grains and zero of the 98 Trip Bolts left.
The upper lamps worked but the high numeral looked like a mirrored E.
Changed to one binary seven-segment face per bit and a separate high bar.
Replaced square inputs with a 13-cell radius-two disc to match the real brush.

## 22:37 · Eight-bit and physical controls

Two workers, nine 850-tick windows, successive live edits without resetting.
Observed 0+0=0, 255+1=0 with carry, 93+78=171, 0-1=255 with borrow,
200-57=143 without borrow, 170 XOR 85=255, 7 XNOR 93=165, 9-9=0
without borrow and a return to 171. Lamp masks and one-hot decode agreed.
With one worker, Q=171 by tick 300. Both startup keys low at 700, high at
800. The first cassette was spent by 800, the bolts by 900, the second
command live by 1000. At 2200 the inspected boiler and leach windows held
949 Steam and 122 Brine cells. These are sampled counts, not throughput guarantees.

## 22:39 · A cropped socket and an empty pipe

After the actual PAINT cut, Undo, Save and Load the first assertion reported
12 Brine cells in the A0 socket. The captured rectangle started at y=130
and excluded y=129, the tip of the disc. Extended observation to y=127.
No change to the socket. The next 1600 by 900 Vulkan run passed all 51
then-current checks including the recirculating greenhouse. At the paused
sample the nozzle had emitted 1,194 times. The native units closed exactly,
350,065 drained = 304,470 injected + 45,595 in the pipe. The cistern,
wet moss and Steam link all mattered.

## 22:41 · First pushed integration, 7e526015bd

Added a Q7 AND Steam interlock to the integrated plant and a separate
Tick Relay pilot on Q7. On a full 2,200-tick fresh World, 2+1 and 93+78
gave identical Steam latch readings (255) but command outputs 0 and 255.
Zero inputs held both cassettes and the counter at zero. Cutting just
(405,414) left Q=171, count=8 and 122 Brine cells at 2,200 but no Steam,
with all 96 Drop Glass and 98 Trip Bolt cells intact. See the
[plant journal](plant-journal.md) for apparatus controls and longer runs.

## 22:43 · A sequencer with a real load

Replaced the small fan under the cold-water feed with an Oil shutter
and catch pan. Program steps 2 and 5 select a sustained level at counts
2 through 4. A delayed pulse and direct copy must coincide before the
shutter responds. Fresh integrated results over 7e526015bd plus the
program and dosing changes, sampled every 100 ticks to 2,200.

| Trial | Q | Count | Program seen | Oil in tray | Steam latch / nozzle command |
|---|---|---|---|---|---|
| Default | 171 | 8 | yes | 275 | 255 / 255 |
| Empty two patches, two workers | 171 | 8 | no | 0 | 255 / 255 |
| All operands dry | 0 | 0 | no | 0 | 0 / 0 |
| Low sum | 3 | 8 | yes | 277 | 255 / 0 |
| Cut glass line only | 171 | 8 | yes | 275 | 0 / 0 |

One worker unless specified. The deliberately cut line retains both
inputs and isolates a single downstream consequence. Timing varies with
placement. The [memory journal](memory-journal.md) includes the two-worker
translation, the pulse tape and the patch changes on held counts.

## 22:46 · Authored edits in a running session

Real Workbench gestures showed that Brine is refused by the live brush.
Pause first. Paused fill, undo, refill and resume drove a probe high and
Q0 low. Erasing the socket restored Q0 high in the same World. See
[the display and controls journal](art-journal.md). The displayed 12-cell
crop issue did not recur. 1,248 visual catalogue checks passed after
classifying this actor-free start as Observer. An anonymous existing
map caller needed an optional ID lookup. Headless Workbench passed 36
checks, including oil delivery and the water ledger. A headless process
can name Vulkan with an empty GPU and no frames. Package qualification
therefore requires the named GPU and nine fresh viewport images.

## 22:49 · Second checkpoint, 154d1477e9

The [builder](../../../tools/worlds/logic_foundry.py) yields 1,536 × 896
Play cells, three independent rear planes and a Workbench equipment block.
The manifest SHA-256 is
`de26c00fca2a4519d0ce5d2def8d809d01223b441d040cebc29c41a0a8e72933`.
The compressed Play file SHA-256 is
`70eeef9c2b91bb6e59fa48c5601fa6633fd2468965416041de48c0fd46f06200`.
The uncompressed 4,128,768-byte stream SHA-256 is
`afac7a0856eab5a22f54bd7c8fb513259d9b728ddb75d7169fee1c427fe79431`.
The map and native runtime remain unchanged for the next trials.

## 22:53 · Full-width display and full-plane storage

On 154d1477e9 plus the two test changes, headless, two workers. Repeated
the nine arithmetic cases in the upper 1,536 × 416 crop using
`test_foundry.gd -- bus`. Each sample now also checks each of 25 leads,
25 lenses, all four selection lamps and C8. All matched after 850 ticks
per case. This catches both a wrong answer and a correct answer behind
a wrong picture.

The [bank test](../../../godot/tests/test_foundry_banks.gd) installed
the entire Play plane. Real plugs alone changed the operands and row
commands. Both data taps, both Seal rows and both lamp rows were read
separately. The eight observations agreed over 4,900 ticks in 60.565 s.
Each command used 200 wet ticks and 180 dry ticks.

| Tick | Operation | Q | Data nibble | Stored A, B |
|---|---|---|---|---|
| 1000 | Initial | 171 | 11 | 0, 0 |
| 1380 | WR A | 171 | 11 | 11, 0 |
| 2380 | 32 + 20 | 52 | 4 | 11, 0 |
| 2760 | WR B | 52 | 4 | 11, 4 |
| 3140 | WR A without clearing | 52 | 4 | 15, 4 |
| 4140 | 255 + 1 | 0 | 0 | 15, 4 |
| 4520 | CLR A | 0 | 0 | 0, 4 |
| 4900 | CLR B | 0 | 0 | 0, 0 |

## 22:55 · Source corrections

The [aperture table](materials.md) now distinguishes moving unchanged
stock from converting Smoke or Steam under the device. A newly painted
slat has its own b=48. A closed bare head can regrow only 48, even if
the original curtain reached farther. The waste check on a charged
Auger uses the old charge count. The first cut already leaves waste.
The [machine-readable index](retrieval-index.json) separates observed
cases, source-only behaviours, failed assumptions and an open question
about sending results back to the input panel.

## 23:01 · A correct answer that still counted once

At `53f3f55aca677a46adcc92b273633a05b9c55d9d` the clean Vulkan
evaluator passed its 55 checks but a new native negative control failed.
From cold, add only one disc at B0 (214,131). The `-- b0` trial held
Q=172 from the 300-tick sample through tick 2,200. The two dispatch rails
stayed inactive, all 96 glass and 98 bolts remained, and the Oil Float
stayed low. Yet the stored count was **one**. A Delay already started
can finish after a brief input disappears. The early edge is consistent
with unequal arrival times. The individual arrival order was not measured.
A correct settled result was insufficient evidence for automatic control.
The pre-fix archive is superseded.

## 23:03 · Check permission twice

Branched the output of AUTO AND Q0 at (216,699). A short direct leg
feeds the west port of a new 296 at (225,705), with the existing pulse
on the north. The same 2,200-tick cold B0 trial now reads count zero,
no program and no Oil. This changes the admission test without making
the clock slower. No extra native rule or delay duration was needed.
The initial extracted launch also exposed Sand as the first brush.
On opening the exemplar, select Brine in the paused editor only. Leave
the legacy saved material list and the user's restore behaviour intact.

## 23:04 · Corrected Play and control checkpoint

At `ed480b1d4111401b095c4b7251473d90d11eaa6f`, the manifest SHA-256 is
`780b7e2e86a7cd2a06b11ae01632f468e34c28a3d53e8ec3c424ebaccd19bf3e`,
compressed Play is
`a32152bce78fd826250680d0447d1ca425aeeba0242fe1ea51350e89bace3d31`
and decoded Play is
`d9689efb7ed76b8a3ab606454e39af1532ae7cba52887a9ed96dde3b8bfcc308`.
The pre-commit headless controls run on this delta passed 42 checks,
including the initial material and radius. The [memory replay](memory.md#reproduce)
passed another 14,320 ticks in each placement. Pulse widths remained
eight and periods 118. Two STEP commands still survived each of four taps,
ZERO cleared all stages and the deliberate cut still limited the count
to three. The [earlier timing table](memory-journal.md) remains historical.

## 23:07 · Windows Vulkan evaluator

The tested source is `f6c929079733dc8bf337e219bc05f5f4fda4159f`, with
the same gameplay and test files and map pair as the preceding
correction. Run the [guide commands](README.md) with
`C:\Godot47\Godot_v4.7-stable_win64_console.exe`. The package command
was `python tools/windows/logic_foundry_package.py C:\Users\_\CyberSand-Logic-Foundry-f6c9290797 C:\Godot47`.
Godot 4.7 stable official `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`,
Windows x64, Vulkan 1.4.312 Forward+, TITAN RTX, 1600 × 900, Rapier
0.35.2, Wave Flow, independent simulation, lighting and panorama.
The native DLL hash is the one above. The builder verifies both Godot
binaries and the actual Git LFS hashes for the native DLL, Rapier and
GEN helper. It allows 60 s for regeneration, 300 s per import or license
command and 240 s for the graphical run. The standalone native trials
have fixed tick budgets and no wall time cutoff.

- The original byte crop and 850-tick windows are unaffected by the change
  at y=705. The corrected Play trials ran in groups `-- b0 live blank`
  and `-- idle cut low` with the worker counts used above, each to
  2,200 ticks. All passed. The earlier five-row results reproduced,
  including 275 Oil for the default and zero for the blank program.
  The added B0 case stayed at 172 with count zero and both stocks intact.
- On the corrected source the complete two-worker bank test repeated
  all eight rows above in 4,900 ticks. The catalogue test
  `res://tests/test_visual_overhaul.gd` passed 1,248 checks.
- The freshly imported Workbench passed 55 checks using automatic worker
  selection. The 1,802-tick sample had 96 Cullet, 98 bolts spent, all
  three links fired, 1,194 ballistic nozzle emissions, zero outside supply
  and 350,065 drained = 304,470 injected + 45,595 stored Water units.
  The Oil sample was **331** here versus **275** in the diagnostic World.
  The hosts, installation and sample times differ. No single cause has
  been isolated. The program controls a window, with actual transport
  setting the dose. The shutter started closed in both cases.
- The archive contains `receipt.json` (GPU, timestamps in native ticks,
  stock counts, water ledger and hashes), `SHA256SUMS.txt` and nine
  captured views. See `Views/06-overview.png`, `Views/07-reactors.png`
  and `Views/08-memory.png`. The UI saves the original authored layers
  before running. The test verifies load, cut, undo and replenishment.
  It supplies inputs and reads snapshots. It never drives a production
  signal. This is Windows evidence only.

| File | SHA-256 |
|---|---|
| CyberSand-Logic-Foundry-f6c9290797.zip | `98daf09594ed4bb8bf46aba5f3a591057194d333c20eb374f8a6ca1792c82605` |
| Logic Foundry.cysstrat | `50449676d748ad76fe22d991a05c777345bd8342ca5d0290e0b80846cc44188f` |
| receipt.json | `bb3dbb9b93a129cffcbb2dcc22746d827ac99f2c17097d8b8e142526e2f57379` |
| Views/06-overview.png | `9cff4149f40b712b1db7cfc60f60aee8f6585f105c4e9977298ae8afe60d5472` |

## 23:09 · Extracted launcher and search checks

ZIP CRC passed. Re-extracted under a path containing spaces, verified
all 5,047 entries in SHA256SUMS before launch and ran a copy of the
launcher with a startup observer and a 220-second process limit.
The observer used the project launcher scene and normal map arguments,
read the layered Foundry-copy via the Workbench loader and inspected
the opening viewport. The local Profile was used. Workbench reported
foundry, extent 1536 × 896, paused, radius 2, material 24, Vulkan,
TITAN RTX. No GPU compatibility fallback was exercised.

The [seven retrieval questions](../../reference/retrieval-questions-logic-foundry.json)
cover operation, timing, arithmetic, glyphs, storage, the program and
recycling. Run `python tools/docs/retrieval_eval.py --queries docs/reference/retrieval-questions-logic-foundry.json --output build/retrieval-foundry.json`.
A separate comparison using the base revision's manifest and original
documents had 31 of 33 default routes in the top five. Q19 and Q32
missed on that baseline as well as in the initial Foundry evaluation.
Rank is a document discovery measure. The fixtures and journals carry
the actual behaviour evidence.
