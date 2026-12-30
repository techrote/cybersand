---
title: Logic Foundry II metering press and wet arrival journal
status: Current
document-kind: guide
scope: Repeating shutters, oil and brine receipts, dry rearm, conversion, isolated native evidence and live Workbench controls
canonical-for: [logic-foundry-press]
last-reviewed: 2026-12-29
related-documents: [materials.md, plant.md, plant-journal.md]
---

# Meter a stroke, then wait for material

**LF2-P01 · Verified in the isolated native fixtures.** The two presses each
take an eight-tick command, open a real shutter, reclose it and report one
arrival when the expected liquid crosses a wet detector. A stroke meters
**release time**. Cells delivered per stroke vary. The raw stream breaks
into drops, so counting Oil Float edges gives a different answer.

Use [press](../../../tools/worlds/foundry2_press.py#L106) on an empty 300 × 240
patch of a version-2 Map. Pass `'oil'` or `'brine'`. Coordinates below are local.
The tested Oil origin is (818,938) and Brine origin is (1154,938). To find a
cell on the corresponding test canvas, add its origin. Give each input its
own wire. The presses need no installable valve, supply block or actor.
The [earlier plant](plant.md) uses a different type of liquid equipment.

| Local Play port | Signal and interpretation |
|---|---|
| (102,0) | Odd Gate 297 reads the command from N. Keep W clear. Tested with 400 ticks between leading edges |
| (299,91) | Diode 294 reads identity at (282,91) near the bottom of the header. High means local stock. A few cells can remain after it goes low |
| (299,144) | Diode 294 issues an arrival pulse. One per witnessed dose, 6–8 ticks wide across both positions. Connect an event receiver here |
| (299,180) | Direct identity readout from a second probe downstream. Drops can chatter. Use for inspection and departure |
| (182,44), 100 × 54 | Native count window containing 5,241 Oil 16 or Brine 24 at installation |
| (65,186), 221 × 42 | Collect discharged cells and count transformed bed tiles by material ID |

## 2026-12-29 23:20 UTC · two pulses, many apparent arrivals

[Top assembly](../../../tools/worlds/foundry2_press.py#L11). A short command
branches at (102,84). The direct leg enters Shutter Cell 228 at (181,96)
from W. The upper leg passes Delay Cells 222 at x = 114,126,138 and comes
down from N. It arrives after the head's 30-lifecycle-step lockout. The
first stroke retracts the single slat at (181,97). The second tries to
regrow it. A passing droplet can postpone physical closure. See the
[head and slat updates](../../../native/src/world_expansion_kernels.inc#L1197)
and [Delay rule](../../../native/src/world_expansion_kernels.inc#L1083).

Initial tests at (64,64) released 14–19 Oil or 25–44 Brine cells in each
of four cycles. The simple side probe saw **14 separate rising edges**
in the first 14-cell Oil batch. Even the far end of its diode rail saw
five rises. One falling stream was enough to overcount a batch by a
factor of five. A longer row of lamps would hide the problem from the
eye. It would still be present in the material logic.

## 2026-12-29 23:22 UTC · qualify the first wet arrival

**LF2-P02 · Reusable detector.** Copy [the throat](../../../tools/worlds/foundry2_press.py#L27).
Constrain the falling material to x = 180. Use Oil Float 286 for Oil or Brine
Probe 287 for Brine. [Identity probes and logic](../../../native/src/world_compound_kernels.inc#L116)
use the live level range. [Moist Cell 224](../../../native/src/world_expansion_kernels.inc#L1133)
sees any neighbouring liquid. This distinction lets the wet contact and
the assay fail independently.

1. At (181,140), identity sets the Seal Relay at (182,140). Its neighbouring Delay at (182,139) eventually resets the Seal from above. The captured identity bridges early gaps between droplets. The Seal itself can set again while the stream falls.
2. Four cells lower, Moist Cell at (181,144) fires once. It needs 24 dry slow updates to rearm. Intervening wet contact restores its recovery counter. Each slow update is [eight world ticks apart](../../../native/src/world_rule_prelude.inc#L35).
3. Coincidence Gate 296 at (190,144) requires both the wet pulse from W and the captured identity from N. A Delay at (194,144) shapes its output. A dry command never supplies either input.
4. Keep the lower identity detector at (181,180) separate. Its raw level falls when the last drop departs. This is independent evidence of flow. The ARRIVED lens can remain bright after the signal ends.

At the first test origin ten 400-tick cycles per fluid produced 20
receipts. The feed arrived before the wet detector fired. Replacing
the identity gate with a wet sensor alone would admit the wrong liquid.
Reducing the interval can encounter the previous dose's refractory
period. Mixed streams within one capture window are unqualified.

## 2026-12-29 23:23 UTC · turn each overflow into a surface treatment

**LF2-P03 · Verified process controls.** The top tray at y = 208 overflows
onto the y = 217 bed, then towards a third catchment at y = 227.
Floor probes drive five small green level lenses. Oil contact converts
Oilcloth 264 to Tar Block 95. Brine converts Copper Laminate 267 to
Verdigris Copper 54. The [contact rules](../../../native/src/world_compound_kernels.inc#L45)
transform the tile. The liquid remains available to reach the next tile.
These surfaces are finite. Reload or replace spent strips for a fresh
run. The shutter and wet detector remain reusable as long as stock,
clearance and a dry interval are available.

Use a fresh start and **radius zero** for one-cell edits. The
[fixture](../../../godot/tests/foundry2_press.gd#L33) applies each fault
before the first tick. None of these twelve negative runs produced a receipt.

| Trial repeated on each recipe | Native result |
|---|---|
| No input, or remove (102,33) from the vertical command | Slat stayed shut. No transfer, wet event or conversion |
| Replace header liquid with Empty | Slat moved and reclosed. Stock, wet and arrival low |
| Exchange Oil and Brine before firing | Oil press delivered 32 Brine cells, Brine press delivered 18 Oil. Each fired Moist once. Stock, coincidence, arrival and product stayed zero |
| Replace (181,140) with inert solid 1 | Correct liquid crossed and reacted. Downstream raw sensor and Moist fired. No receipt |
| Plug (180,102) with solid 1 | Header still reported stock. Trapped liquid obstructed the returning slat. No transfer into the tray, wet detector event or receipt |

If a controller is waiting, inspect the stock level, slat, assay,
downstream raw line and actual tray in that order. A missing receipt
can mean a disabled detector even after a real delivery. Retrying
without inspecting the tray can double-dose it. This press reports
passage at the detector. A new obstruction **after** that point can
prevent collection and is outside the receipt guarantee.

## 2026-12-29 23:26 UTC · installed positions and translated controls

Adding live indicator strips moved the isolated Oil receipt by about two
ticks and changed the apparent number of raw contacts at the far end.
Reran with all final Play cells. Read the actual port at the destination
when relocating or connecting a receiver. A constant wire delay is unsafe.

| Recipe and origin | Workers | Cells transferred per 400-tick cycle | Cumulative converted tiles | Receipts |
|---|---:|---|---|---:|
| Oil (818,938) | 1 | 19,19,18,17,20,20,19,17 | 10,10,43,71,71,71,71,71 | 8 |
| Brine (1154,938) | 1 | 36,27,35,38,37,41,33,40 | 10,54,71,71,71,71,71,71 | 8 |
| Oil (837,951) | 4 | 13,16,15,12 | 10,10,10,42 | 4 |
| Brine (1173,951) | 4 | 40,35,39,40 | 10,66,71,71 | 4 |

The bench wets a source probe above the input at tick 40 of each cycle
and removes its single Brine cell at tick 48. Across the two unshifted
positions the slat withdrew at ticks 138–139, Moist rose at 187–189 and
the receipt rose at 220–222. It lasted eight ticks there. The translated
Oil pulse lasted six. All 24 positive cycles ended with a closed slat,
dry probes and a reset Seal. Header plus tray still held 5,241 liquid
cells each time. These are cellular Oil and Brine counts. The separate
Water system uses a different mass ledger.

### Reproduce the isolated trials

Source delta over `715a66ae7849b21e7b304df7b7c9f1ba2ebefca1` on
`feat/logic-foundry`. Windows x64, Python 3.13, Godot 4.7 stable
5b4e0cb0f, Rapier 0.35.2. Native diagnostic World, 1536 × 1216 full
window, bridge default liquid policy plus Wave Flow. No renderer.
Each case has a fixed tick budget. No external deadline. The isolated
trials exclude the program sender and downstream receiving network.

```powershell
python tools/worlds/foundry2_press.py
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry2_press.gd
```

Generated fixtures stay in `build/press-v2`. Each printed cycle gives
the newly delivered count, cumulative converted count, slat edges, raw
upper contact count, Moist edges, coincidence edges, receipt edges and
raw lower contact count. Positive ticks are rises and negative ticks are
falls. SHA-256 identities for the Windows run follow.

| Artifact | SHA-256 |
|---|---|
| Oil JSON | `660b734c051688ef6822db7cdbbc673ddfea964cb08dabbde17aea31a0d87d75` |
| Brine JSON | `fee5d6a12b48e075ac50f69986904e767005e7b3dca3c5b9d8f0e57b8bedc100` |
| Godot runtime | `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8` |
| Native DLL | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |

## 2026-12-29 23:31 UTC · live operating controls and restoration

**LF2-P04 · Verified in Workbench, headless.** The first integrated start
was refused before Play. Two of its fixture names had 52 characters,
exceeding the [40-character limit](../../../godot/scripts/light_fixtures.gd#L35).
Shorter names in the generator restored admission. The next
[interactive test](../../../godot/tests/test_foundry2_controls.gd#L96)
passed 129 checks at a 1600 × 900 window setting on the 1536 × 1664
start. This checks the normal camera-relative Workbench mouse event
path and native readback. It does not measure Vulkan appearance.

1. In Play with the default radius-two Oil brush, start with P. B0 was 0 and Q0 was 255 at tick 342. Both values came from the published Odd Gates at (214,141) and (214,390).
2. Left-click (214,131) while running. The observed stroke at tick 343 filled 13 B0 cells. B0 became 255 and Q0 became 0 by tick 685. Right-click at tick 686 emptied B0. Q0 returned to 255 by tick 1028. The native World generation stayed unchanged.
3. Right-click AUTO at (113,686) and left-click MIX 1 at (170,878). Their leads read 0 and 255 at tick 1097. Each stroke changed only the 13-cell disc inside its 9 × 9 socket. The test pauses **after** settling to read back those individual material IDs from PAINT.
4. **Restore Start keeps the edited sockets.** AUTO still had zero Oil cells and MIX 1 still had 13 at restored tick zero. To recover the original order, reopen the map from Maps. Live strokes use the [running brush](../../../godot/scripts/workbench_paint_editor_controller.gd#L778) and [authored stamp recorder](../../../godot/scripts/shared_workbench.gd#L2983). Pause before painting when you need edit history.

The Workbench run used the same Windows runtime and DLL as above, an
isolated APPDATA under `build/press-v2/profile`, the repository operation
watchdog and the local integration over the same base. The early V2
`.json` SHA-256 was `a1f94ae69b2aa5353b330971a350b0c922c666030fe23ebb80ba7f1b83d278a8`
and `.play` SHA-256 was `7f4b4a88c5c864a26c3b8b96b60984f2b86f8aabe9bb8e0463eb26ab81cad20b`.
Later integration runs can have different native sample ticks.

```powershell
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/test_foundry2_controls.gd
```

## 2026-12-29 23:33 UTC · wet hold, departure and rearm

**LF2-P05 · Verified sustained contact.** In the
[rearm trial](../../../godot/tests/foundry2_press.gd#L111) place a single
solid 1 at (180,145) and five Oil cells above it, y = 140…144.
Neither detector nor its state is painted. For 600 ticks both monitored
sidewall cells stayed in contact. The top header remained untouched.
Moist emitted once at ticks 1–8. The receipt was high at 38–45. No
other rise occurred during the hold.

Remove only the stopper at tick 601. The seven-cell watch region from
y = 139 through 145 first cleared at tick 606. It stayed empty for
315 consecutive ticks. All five Oil cells appeared in the tray. Departure
caused no new receipt. A normal command at tick 921 then produced Moist
at 1067–1074 and exactly one further receipt at 1100–1107. The tray
ended with 27 Oil cells, including 22 from the header.

An initial attempt to inspect b through `inspect_pressure_cell` failed
because the dictionary lacks that field. The material lab inspector
does expose b, but the [observation adapter](../../../godot/native_extension/cyber_observation_values.hpp#L20)
bounds coordinates to [1024 × 1024](../../../native/include/cybersand/demo_snapshot.hpp#L14).
At y = 1082 this inspection was rejected. A second translation 128
cells north allowed direct inspection at (999,954). Moist b was 24 at
tick 600 and 0 at 920. It produced receipts at 36–43 and 1098–1105.
The physical edge test runs at both positions. Use this command for
these two trials alone after generating the fixtures above.

```powershell
& C:\Godot47\Godot_v4.7-stable_win64_console.exe --headless --path godot --script res://tests/foundry2_press.gd -- --rearm
```
