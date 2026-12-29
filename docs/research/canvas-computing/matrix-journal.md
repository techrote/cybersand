---
title: Logic Foundry delivery matrix and patch contacts
status: Current
document-kind: guide
scope: V2 counter display, thermometer decoding, independent pixel programming and retained inputs
canonical-for: [logic-foundry-delivery-matrix]
last-reviewed: 2026-12-29
related-documents: [display.md, memory.md, circuits.md]
---

# Delivery matrix

The **CHARGE** cabinet is an 8 × 5 native display. The amber numeral is the
number of stored arrivals. The green image shows a drop falling into a
crucible, then a check at eight. Each arrival selects a different wired image.
The animation waits as long as the source count does. The crucible represents
progress through a batch. Its height tells you nothing about liquid volume.

## LF-V2-D01 · Read a frame

Use [matrix(m,x,y)](../../../tools/worlds/foundry2_display.py#L74) on a
version-2 Map with a free 668 × 300 rectangle at (x,y). Coordinates below are
local to its upper left. All wiring, lamps and the idle reference go on Play.
The rear Scripted plane carries trim and legends.

| Local position | Readback |
|---|---|
| (12 + 53i, −1), i = 0…7 | North inputs, earliest event on the left. After three events expect 11100000 |
| (12 + 53n, 15), n = 0…8 | Decoded rail n. Exactly one high with a settled prefix |
| (20 + 53n, 28) | Green frame indicator beside the number |
| (470 + 26c, 77 + 40r) | Last gate for pixel (c,r), c = 0…7, r = 0…4 |
| (470 + 26c, 90 + 40r) | Corresponding lamp centre. Read columns from left to right |

The [decoder](../../../tools/worlds/foundry2_display.py#L26) puts each
input on the west port of one Fork Relay 295 and the north port of its
predecessor. The west port of frame zero comes from a sealed Brine 24
reference at (3,14) through Brine Probe 287. The last north port is dry.
So frame n means the nth event has arrived and the next one has yet to
arrive. The [native port rule](../../../native/src/world_compound_kernels.inc#L140)
explains why a hole in the prefix can light **two** frame lamps. Their
images then XOR together. Check the incoming wires and the stored stages
before editing the bitmap.

## LF-V2-D02 · Change one pixel

Count columns and rows from the top left starting at zero. Choose frame
n from 0 through 8. On Play pause the World, set radius zero and **replace**
the existing cell at

```text
X = x + 14 + 53n
Y = y + 46 + 40r + 4(7 − c)
```

Use **Diode Plate 294** for on and **Odd Gate 297** for off. Erasing the
contact cuts off the earlier frame columns. The upper wire of each group drives
the rightmost pixel. For example, change (173,46) from 297 to 294 to add
a green dot at the top right of frame three. The top byte changes from
E0 to E1 in hexadecimal. Frame four is unaffected. Restore 297, resume
and allow for lamp decay. The [first console](display.md) uses a different
patch convention involving a missing diode.

For a new set of pictures pass nine frames of five row bytes each to
`matrix`. Bit 7 is on the left. Every pixel can be selected in every frame,
including zero. The 360 choices are material placements. The [row
builder](../../../tools/worlds/foundry2_display.py#L49) crosses horizontal
pixel wires with vertical frame lines. The centre emits H XOR V. The
eastern Odd Gate cancels V again. A diode there passes H XOR V unchanged,
including this frame. The southern correction still restores V for all
lower pixels. This applies the [PGM technique](memory.md#lf-m07--pgm-transition-sequencer)
to 40 horizontal outputs.

## 29 December 2026, 23:20 UTC · First layout

Windows x64, branch `feat/logic-foundry`, starting checkpoint
`715a66ae7849b21e7b304df7b7c9f1ba2ebefca1` plus the local display changes.
Tried adjacent Fork Relays instead of differentiating successive frame
bitmaps in software. A direct contact then changes a single frame without
forcing the player to patch the next one to cancel the change. A four-cell
pitch works because the restored vertical output of one crossing is the
source of the next bypass.

## 23:23 UTC · A late bottom row

**Disproved** a 300-tick allowance for the first layout. It had 50 cells
between rows, eight separately spaced leads per row and 23 × 16 lenses.
The headless bench on a 768 × 512 World at (93,150) with one worker and
(64,161) with two workers gave 32 failed comparisons. At frame four the
bottom gate byte still read 238 from frame three instead of 46. In another
case the correct frame-one gate byte 81 appeared alongside a lingering lamp
byte 241. The latter alone could be explained by afterglow. The former
required shortening the signal path or allowing longer between reads.

## 23:25 UTC · Folding the output bundle

Replaced the separate runs with an eight-cell-wide ribbon. Adjacent Diode
Plates read west only. Stagger the southward turns by two columns to leave
their west ports quiet. Take the furthest output first. This reduces the
row pitch to 40 cells and permits 23 × 26 lenses. The first frame-one
sample sweep at the new placement still found a wrong lamp at 320 ticks.
Treat these lamps as visual receivers. Use the source Seals for control.

## 23:27 UTC · Testing the authoring boundary

In a 1536 × 1664 version-2 Map, called `foundry2_control.reader(m)` and
checked that (132,952) had space for this cabinet. All eight incoming
ports on row 951 were Odd Gates. Called `matrix(m,132,952)` there and
placed a second copy with every input row byte complemented. Exactly 360
Play cells differed, each at the corresponding LF-V2-D02 address. The
original contacts were 173 Diode Plates and 187 Odd Gates. Both Scripted
planes remained identical. This checks the geometry of every editable
site. The live test below edits one of them through a count, reset and
reselection.

## LF-V2-D03 · Reproduce the native bench

Run from the repository root with an imported Windows project and its
native extension present. Use a fresh PowerShell process for the temporary
profile. Allow ten minutes in a busy workspace.

```powershell
python tools/worlds/foundry2_display.py
$env:APPDATA = Join-Path $PWD 'build/matrix-v2'
& 'C:\Godot_v4.7-stable_win64_console.exe' --headless --path godot --script res://tests/foundry2_display.gd
```

Python 3.13.16 wrote the fixture to `build/matrix-v2/cells.json`.
[The test](../../../godot/tests/foundry2_display.gd#L80) applies the
material rectangles to an empty native World. Above the eight ports it
uses independent Seal Relays 298 with wet set and reset pads. A 40-tick
radius-two Brine contact suffices on this bench. The checks operate on
real retained inputs with those pads dry. No test writes a charge byte.
The source count here is independent of the plant, isolating display
failures from delivery timing.

Windows x64, Godot 4.7.stable.official.5b4e0cb0f, Wave Flow, default
liquid policy, full 896 × 512 window. First origin (132,184) matches the
chunk alignment of (132,952). The second shifts by (−29,11). The run
used no process timeout. The 500-tick windows include the wet contacts.
The test checks gate A ≥ 240 and lamp A ≥ 48 independently at the end
of each window. It also reports the last wrong sampled image at 20-tick
intervals. A zero there means no mismatch sampled. It cannot rule out
shorter transients.

| Local evidence | SHA-256 |
|---|---|
| Windows x86-64 native DLL | `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447` |
| `tools/worlds/foundry2_display.py` | `53934669532a61203687bfa5e316950f06b3fc5e7e0cbcdb96b9ba31240fd923` |
| `godot/tests/foundry2_display.gd` | `e0a048aa101ef4a5d7355e1f545a2fa40df0aa49d7917a03c5b0ab80a33d42ca` |
| `build/matrix-v2/cells.json` | `0c2feffd6bd300106d53ff43c901f28fb5d08ab7c34e1dca9efb8fa814be9971` |

## 23:28 UTC · Retention, a cut lead and a one-pixel edit

**Verified in the native bench.** Both placements passed all 15 windows
each, 15,000 ticks in total, exit 0. Every endpoint checked the nine
decoded gates, nine indicator centres, 40 pixel drivers and 40 lens
centres. The 20-tick observations also showed why a short wait can
mislead.

| Placement and workers | Latest wrong driver sample | Latest wrong lens sample |
|---|---|---|
| (132,184), one | 280 during reset | 360 entering four |
| (103,195), two | 280 during reset | 360 entering seven |

With all pads dry the cabinet showed zero. Pulsing the eight set pads
in order advanced through the digits and the charging sequence. At one,
erasing (12,−1) brought back zero while the upstream Seal stayed set.
Repainting Odd Gate 297 restored one. At three the patch above changed
the displayed row bytes from `224 32 245 49 238` to `225 32 245 49 238`.
Four through eight retained their original images. Resetting all Seals
gave zero. Setting the first three again showed the patched frame.
Restoring 297 removed only the added dot.

Allow 500 ticks from an input change for these layouts. The integrated
machine can take longer from physical arrival to a visible result because
its counter and cables precede the display. The headless evidence here
measures cell state. It cannot establish the brightness of a Vulkan view.

## LF-V2-D04 · 23:45 UTC · Eight receipts and a dry limit bank

The [order bench](../../../godot/tests/test_foundry2_eight.gd#L16) loaded
Play x32…799, y660…1251 into an 800 × 640 World, shifted up 640.
A test-only Oil socket at (70,692) drove Moist Cell 224 over the existing
Synaptech return to (94,696). Move LIMIT from (322,815) to (534,815).
Eight 48-tick wettings, 760 ticks apart, each gave one eight-tick pulse at
(94,755). The address selected Oil, Bath, Bath, Oil, Oil, Bath, Oil, Bath.
Every frame from zero through eight matched all 40 drivers and lenses.

At tick 6,840 all eight count Seals were high, the address empty and RUN low.
Drying the last LIMIT and sending a ninth pulse left frame eight and
the [terminal stop](../../../tools/worlds/foundry2_control.py#L80) intact.
ZERO at (80,732) produced an 86-tick command and restored zero, RUN and
address one. The [qualifier](../../../tools/worlds/foundry_memory.py#L15)
uses delayed overlap. Closely spaced or overlapping commands and actual
press throughput are outside this crop test.

Windows runtime and settings as above, two workers, no timeout. Local
delta over `85c0b2db9d`, Play SHA-256
`b387e426bba269a0c70431fd8b9c1ae708458566d5d39cd57bb717f6426f695e`.
Passed 8,560 ticks in 103,089 ms. From the source root run

```powershell
& 'C:\Godot_v4.7-stable_win64_console.exe' --headless --path godot --script res://tests/test_foundry2_eight.gd
```
