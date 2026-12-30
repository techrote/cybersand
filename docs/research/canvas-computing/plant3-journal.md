---
title: The Logic Foundry III priming regulator and experiment log
status: Current
document-kind: guide
scope: Pending orders, stock interlock, communicating tanks, physical pulse receipts, corrosion treatment and alternate program save
canonical-for: [logic-foundry3-plant]
last-reviewed: 2026-12-30
related-documents: [press-journal.md, materials.md, plant.md]
---

# A shutter that waits for its charge

## LF3-P01 · Which light means the plant has material?

The two [regulated presses](../../../tools/worlds/foundry3_plant.py#L139)
fit an empty 360 × 280 patch each. Pass `press(m,x,y,'oil')` or
`press(m,x,y,'brine')` on a version-2 Map. Everything that decides,
stores, moves or reacts lives on Play. The [second Foundry](press-journal.md)
checks identity in the falling stream. This design also checks stock
**before spending the stroke**. PENDING can be high for hundreds of
ticks after the request wire has gone dark.

Coordinates here are local. Add the chosen origin. The native bench
uses Oil at (992,1216) and Brine at (1376,1216), then moves each to
(39,51) in a smaller World. Use radius zero when repairing one cell.
A lamp can stay bright after its wire falls.

| Local cell | Function |
|---|---|
| (102,0) | North command, eight high ticks. Leave the west side of the vertical Odd Gates clear |
| (119,91) | Indicator on the reserve side of the divider. The right chamber may be dry |
| (122,108), (156,137) | Staging chamber gauge and its inverted LOW line. A sealed Brine reference provides the constant. Low stock or an incorrect liquid lights the red lens |
| (168,108) | Actual permissive at the delivery wall. An Oil Float 286 or Brine Probe 287 sees the specified liquid on its own side. The two gauges can disagree during filling |
| (182,107) | Pending bit, Seal Relay 298. Further writes before release coalesce into this one order |
| (194,108), (182,106) | Accepted stroke and its delayed return into the north reset |
| (234,120), (234,121) | Shutter Cell 228 and its single retractable slat 229 |
| (359,168) | East ACK, one pulse on qualified physical passage. Extending the lead by sixteen 294 diodes worked in the bench |
| (359,204) | East raw identity signal. The contact can chatter between droplets |

### Rebuild the control

Follow [regulator](../../../tools/worlds/foundry3_plant.py#L13). Pending
comes down from N into Coincidence Gate 296 at (182,108). The chamber
sensor feeds W on the same row. A low W holds the order indefinitely
under the stock [Seal and AND rules](../../../native/src/world_compound_kernels.inc#L116).
This does not reserve a volume. It tests material next to the wall.
Do not use a mixed header to assay purity.

When the two signals meet, Delay Cell 222 at (189,108) forms a bounded
launch pulse. A short [Synaptech 146](../../../native/src/material_renaissance_exotic.inc#L308)
line turns west at (195,103). Its last cell drives three descending Odd
Gates into the Seal's reset. The pending bit is consumed by a launch.
A separate acknowledgement follows only when liquid actually arrives.
A blockage downstream of this test can still cost a stroke.

The pulse splits at x = 198. One copy goes around three Delay Cells
and one passes through them. The disjoint pulses merge at Odd Gate 297
at (234,115), above the [shutter](../../../native/src/world_expansion_kernels.inc#L1197).
The second pulse comes after its 30-step lockout. Occupied cells can
delay reclosure. Leave enough time for the outlet to dry before trying
again. The repeated bench commands were 500 ticks apart.

In the [assay](../../../tools/worlds/foundry3_plant.py#L62) the upper
wall at (236,164) remembers the specified liquid through a brief gap
between drops. Moist Cell 224 at (236,168) supplies an arrival event.
Their AND and a Delay produce the receipt. See the [sustained-contact
test](press-journal.md) for the dry rearm period. A pending bit, a
stroke, a receipt and a measured amount are four distinct observations.

## LF3-P02 · Diagnose a dry order and clear a plugged divider

The [cistern](../../../tools/worlds/foundry3_plant.py#L42) contains
8,122 cellular units of the selected material. The four rectangles in
`FEED` use x, y, width, height. Leave the small Brine reference below
the tank intact. No press uses Water equipment or a hidden refill.

| Area | Initial content |
|---|---|
| (50,55,69,67) | 4,623 reserve cells |
| (119,64,4,22) | 88 cells in the raised transfer bore |
| (123,55,45,67) | 3,015 cells on the staging side |
| (168,116,66,6) | 396 cells between that chamber and the shutter |
| (97,210,244,54) | Tray inspection area, initially free of the feed liquid |

1. To test a dry transfer, clear only the four fluid rectangles. To
   test a wrong charge, exchange Oil 16 and Brine 24 there. Issue the
   north command. The slat must remain in place. PENDING and LOW
   should both be lit after the command has passed.
2. Correct the charge. On the bench, replacing just those rectangles
   at tick 520, without a second request, released the pending order.
   A second attempted write during the dry wait still gave one delivery.
3. For a mechanical blockage leave the reserve full, replace the bore
   with solid 1 and empty the last two feed rectangles. After a request,
   remove only the 4 × 22 stopper. Let the reserve pour into the empty
   staging side. Watch the right wall, then the slat, then ACK. No part
   of this test paints the sensor, register, actuator or detector state.
4. Before retrying a launch that appears to be lost, inspect the tray.
   A disconnected output can hide a real release. A severed reset can
   repeatedly trigger the head. Reload the original map for a clean trial.

The Oil bed turns Oilcloth 264 to Tar Block 95. In the Brine press,
Copper Laminate 267 becomes Verdigris Copper 54. In addition the two
unsupported strips of Bare Mesh 316 at y = 249 corrode. Their Rust 29
falls through the openings, allowing more liquid to reach the bottom
bed. These are finite surface reactions. See [the contact rules](../../../native/src/world_compound_kernels.inc#L47)
and [the mesh kernel](../../../native/src/world_expansion_kernels.inc#L201).
The stock detector and shutter can be reused after the mats have reacted.

## LF3-P03 · 2026-12-30 UTC experiments

**00:01 · First regulator.** At the initial positions (1344,1024) and
(1728,1024) each unbaffled header held 8,302 units. Three commands per
fluid gave one receipt each, 232 ticks after input. A dry chamber left
Pending high after tick 500. Filling alone at 520 made a receipt at
642. The return path can therefore reset the bit without borrowing a
clock or signal from the program.

**00:03 · Failed low opening.** The first divider left a 4 × 14
opening starting at y = 108, very close to the sensing height. Removing
its stopper at tick 520 left both presses waiting through tick 2500.
A liquid elsewhere in the vessel did not guarantee contact at the
delivery wall. Moving the opening up to y = 64 and increasing its
height to 22 produced a falling stream and eventually a wet pickup.
This changed both geometry and head, so the result cannot identify
which change mattered more.

**00:04 · Recovery.** In the raised-bore Oil trial the staging side
held 740 cells after 481 unblocked ticks. The delivery probe was still
dry. Near the threshold its signal flickered, finally exciting the
launch Delay. Once the return cleared the Seal, further surface
motion issued no additional order. The thin first dose delivered
only three Oil cells. This is why the controller counts arrivals and
the observer counts tray material separately.

**00:06–00:07 · Final isolated controls.** Two negative windows used
no input and a removed Odd Gate at (102,10), respectively, for 600
ticks each. Neither case moved a slat or emitted a receipt.
A depleted header and the wrong stock both prevented all motion
through tick 500. Restoring valid material at tick 520 cleared Pending
at tick 571, then released exactly one batch in each case. Oil delivered
54 cells with ACK at 648. Brine delivered 77 with ACK at 642.
Opening only the plugged bore at 520 instead gave one Oil receipt at
1594 and one Brine receipt at 1148 in separate trials. The dry and
wrong-stock cases ran to 1500, plugged to 2500. No further command
was issued during recovery.

| Recipe and origin | Workers | Four deliveries in cells | First ACK, width | Reacted tiles at tick 2000 | Rust below y = 253 |
|---|---:|---|---|---:|---:|
| Oil (992,1216) | 1 | 50, 41, 32, 30 | 276, 6 | 71 Tar | 0 |
| Brine (1376,1216) | 1 | 67, 62, 58, 53 | 274, 6 | 260 Verdigris | 6 |
| Oil (39,51) | 4 | 50, 35, 32, 29 | 271, 8 | 71 Tar | 0 |
| Brine (39,51) | 4 | 72, 70, 55, 61 | 271, 8 | 275 Verdigris | 5 |

Both positions gave one ACK per normal command, unchanged at the
sixteenth added output diode. Origin, World size and worker count
changed together. These timings do not identify a worker effect.

**One order can produce multiple doses after a wire break.** A one-cell cut in the reset line at (190,103) left Pending
high after a single Oil command. Instead of one launch the bench saw
four, at 180, 298, 416 and 534. The slat opened twice but Moist had
only one rising edge. The corresponding Brine fault launched at 178,
296, 414 and 532. A functioning receipt wire cannot substitute for a
closed reset path. Restore Synaptech 146 and reload before testing
from a clean start.

### Reproduction and boundaries

Local changes over `fd2703ecdcabfed4a81821cdeed3deee8d3acb49` on
`feat/logic-foundry`. Windows x64, Python 3.13, Godot 4.7 stable
5b4e0cb0f, Rapier 0.35.2 and the unchanged CyberNativeCellWorld DLL.
The [test](../../../godot/tests/foundry3_plant.gd#L45) ran headless
with default bridge liquid policy, Wave Flow and a full native
simulation window. The large fixture is 1792 × 1536 and the small
one is 512 × 384. Neither includes the integrated program or renderer.
Fixed tick budgets, no external deadline, exit 0. Feed inventory
counts cellular Oil and Brine. It is separate from the mass ledger
for [the Water loop](plant.md).

```powershell
python tools/worlds/foundry3_plant.py
$env:APPDATA = Join-Path (Resolve-Path build/press-v3) 'profile'
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry3_plant.gd
```

For just the interlock cases append `-- dry wrong plug`. The test
paints Brine beside the bench command probe at tick 40 and removes
it at 48. The dry case repeats that input at 320–327. The normal
sequence repeats every 500 ticks. Edge lists record Pending, accepted
launch, return, slat absence, Moist, ACK and the extended ACK. Negative
ticks mark falling edges.

| Local artifact | SHA-256 |
|---|---|
| Oil input | `c4a57f1df6d86e30a13534cf8eb6357eaf4b438c32335a396fc0093b451505f2` |
| Brine input | `e525f40839f13b3dc4d08ba4ff78a9ee5873bf2b93d127c4415df350941216ff` |
| Native DLL | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |

## LF3-P04 · 2026-12-30 00:10 UTC, route a saved edit into Oil

The [Workbench gesture test](../../../godot/tests/test_foundry3_controls.gd)
opened the integrated 1856 × 1856 Foundry III, then edited the first
instruction using the paused Play brush at radius two. Right-click
(266,425), left-click (266,465) and right-click (266,1081). This
changes the immediate from 1 to 2 and the Oil jump from 3 to 2.
Each 9 × 9 socket was compared before editing, after editing and after
saving and reopening the layered start. The three Oil Float values
after the run were low, high and low.

On the candidate tested at tick 2600, the Oil tray held 91 Oil cells
and 71 Tar Blocks. The Brine tray had zero Brine and zero Verdigris.
All 53 checks passed. This endpoint establishes which route received
material. It does not count individual slat changes or prove later
instructions. The run used the same Windows native artifact and Godot
version as the press bench, with an isolated APPDATA and the normal
Workbench watchdog. This was a headless run. No Vulkan image was
assessed here.

```powershell
$env:CYBERSAND_PIXELBOATS_OUTPUT = Join-Path (Get-Location) 'build/alternate3'
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_foundry3_controls.gd
```

The inherited output variable names the test artifact directory.
The candidate `foundry3.play` SHA-256 was
`d2326f73816b90f28da411e7a8127c9a1c46c406503a6f0535fbe7fd473cc43a`,
`foundry3.json` was
`b8c5e06b81bbbe573f218851fc104e0917a32078d1d244e5bf52813327f47e29`
and the exported `Alternate III.cysstrat` was
`efe07bd85d83dc0a3cf3f3342c23d67eb1932684b1752bf850b99b62b5b5ab88`.
The test generates a unique temporary save name. Use the cell and
input observations for comparison across reruns.

## LF3-P05 · 2026-12-30 00:15 UTC, countdown program

The JZ revision adds a branch based on a zero result.
[The controls fixture](../../../godot/tests/test_foundry3_controls.gd)
now samples both variants at or after tick 3700. Run the previous
command without extra arguments for Alternate or append `-- loop` to
export `Countdown III.cysstrat` instead. Start with the original
Foundry III map. Pause on Play with Oil at radius two. For each
column use the same x with each y listed below.

| x | Right-click to clear | Left-click to fill |
|---|---|---|
| 266 | 425, 1001 | 465, 585, 625 |
| 344 | 325, 465, 505, 625 | 425, 865, 1041, 1081 |

The [instruction field order](../../../tools/worlds/foundry3_cpu.py#L49)
makes PC0 load 2 into R0 and jump to PC1 on Oil. PC1 subtracts 1.
With JZ set it requests Oil and returns to PC1 while nonzero, then
requests a Brine bath and branches to PC3 on zero.

On the local JZ map over `a0ec1752656c4f7f51a41cb2de0a4ed26ec3f378`,
the Countdown headless Workbench trial passed 163 checks. All thirteen
switches survived save and reopen. At tick 3701 the Oil tray held 95
Oil cells and 71 Tar Blocks. The Brine tray was still empty of Brine
and Verdigris. This is a first-delivery test. It does not certify the
later branch sequence. The trial used the same Windows runtime as
LF3-P04, an isolated profile and the following pre-distribution files.

| Artifact | SHA-256 |
|---|---|
| Foundry III Play | `daea1255331f0d779991f409b770f94b2e20ca75ee8f7edf12f6530cc1dc5ae6` |
| Foundry III JSON | `9a910d573d97e36bc02488014113ca878386e57e76f25bf9f4cf56155272c9f6` |
| Countdown export | `03212a4db58a8ad780d80987f000e7f7188e5c517e2f9d5c968d77c8fe060ff7` |
