---
title: The Logic Foundry display and scenery experiments
status: Current
document-kind: guide
scope: Chronological experiments with native glyphs, lamp decay and static Strata authoring
canonical-for: [logic-foundry-display-journal]
last-reviewed: 2026-12-29
related-documents: [display.md]
---

# Display and scenery experiments

All entries below are on Windows x64, branch `feat/logic-foundry`. The initial
base was `99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b` plus the Foundry authoring
delta. Later entries identify their own checkpoint.
Times are UTC. The [display reference](display.md) gives the exact cells.

## 29 December 2026, 22:30 · drawing behind the machine

Read the Stockworks and lit variant builders, the Workbench layer document
and `light_fixtures.gd`. The v2 writer in `tools/exemplar_maps/art.py` could
set ambient light but omitted fixture positions. Maps already accepted
`lights`, so the writer now includes that field when supplied. This kept the
existing light editor, save ownership and renderer. The three rear planes
are static in ordinary Workbench, even the one named Scripted.

## 22:32 · first cabinet fit

Built a 1536 × 896 empty Play test with `dress` in
`tools/worlds/foundry_art.py`. Verified that Play stayed empty. Three bays
left a dark connecting trunk at rows 412–425. The observation slit sits
above the racks so the one-cell buses never run across the bright planet.
Before any modules, the writer counted 769 Scripted, 4,137 Effects and 3,935
Background rectangles, each below 32,768. A flat preview established
clearance only. It could not establish Vulkan brightness. The layout uses
one grazing key, four cold spots over the mill, two over memory and two warm
spots over recovery. The engine selects the actual lighting pass.

## 22:34–22:35 · crossing as a selectable tap

A lamp slab leaks into adjacent lamps. Instead of painting a single glowing
digit, placed four one-hot rails through 25 independent clusters. Each
crossing recombines two copies of the horizontal input on its south exit.
Removing just the cancellation diode leaves one copy to select the pixel.
This also avoids hundreds of independent brine sources. The two inverter
sources are closed 3 × 3 charges. The carry lamp needs a Fork Relay because
the final generate term can still be high while a bitwise mode is selected.

First fixture with 5 × 5 square inputs passed all four modes, carry mask,
one-pixel edit and repair. That fixture used test rectangle writes. A
radius-2 brush deposits a disc and would leave corner stock in the square
socket. Changed to the shared 13-cell pad, a central probe, ordinary disc
edits and full material finishes in the fixture. Only the new disc run
below is used for timing.

## 22:36 · lamp history and cut-link control

From the repository root, allow 120 seconds for each command.

```powershell
python tools/worlds/foundry_display.py
& 'C:\Godot47\Godot_v4.7-stable_win64_console.exe' --headless --path godot --script res://tests/foundry_display.gd
```

Python 3.13.16 produced `build/foundry-display.json`, SHA-256
`cae531a37e5cac52dac21f1a0fad74e02e798d5ad9207c3c1dd81d1cd36e2675`.
Godot 4.7 stable 5b4e0cb0f, Rapier2D 0.35.2, native Windows DLL SHA-256
`2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`.
The test translates the display 1,024 cells west into a 512 × 512 World
with one worker, Wave Flow and the default liquid policy. It samples all 25
lead and lamp pairs after 600 ticks per change. No write touches gate or
lamp state. Both sets of measured rows agreed at every checkpoint.

| INV BIT, carry input | Decoder and mode lamp mask | C8 light | Five pixel rows, west is bit 0 | NW lead / lamp last transition, ticks since edit |
|---|---|---|---|---|
| 00, low | 1 | off | 4 4 31 4 4 | none |
| 10, high | 2 | on | 0 0 31 0 0 | 123 / 228 |
| 11, high | 8 | off | 0 31 0 31 0 | 107 / 212 |
| 01, high | 4 | off | 17 10 4 10 17 | 122 / 126 |
| 00, high | 1 | on | 4 4 31 4 4 | 105 / 206 |
| 00, remove (1344,270) | 1 | on | 5 4 31 4 4 | 2 / 6 |
| 00, restore Diode Plate | 1 | on | 4 4 31 4 4 | 3 / 108 |

The northwest pixel flashed during ADD to SUB even though both glyphs
require it dark. A transient arrived on the wire and the lens continued to
report a high after the driver went low. This disproves treating the panel
as edge-safe. After the repair the lead went low at tick 3 and the lens
fell below 48 at tick 108. The extra 105 ticks are a measured threshold
delay in this run, not a universal time to black. The long control bus on
the integrated machine adds travel before any of these local effects.

The 168 × 64 Playbook motif passed Godot's `--headless --check-only` for
`res://scripts/workbench_playbook_art.gd`. It is a map picker illustration.
Vulkan and the complete facility need separate inspection.

## 22:38–22:39 · fit and close-up on Vulkan

Inspected `test_workbench_foundry.gd` captures from Godot 4.7 Forward+
Vulkan, NVIDIA TITAN RTX, 1600 × 900, same Windows DLL. The second
integrated trial's overview at tick 1802 showed a plus and an unlit C8.
Its lower-left bank was still sparse. The third trial added register and
counter detail. Its `03-decoder.png` at tick 429 had SHA-256
`b725ca9cc55303e6f7536b0c09e3f123ab4e59bc30351938cccf4b443adcceca`.
The four mode labels were hard to read. Small LED White letters looked
dark violet in places, despite the pale colour in the flat preview.
Changed the operation labels to cyan and amber, and the bridge lettering
to the same accents and pale steel against carbon fibre. Regenerating
the fixture left the Play hash above unchanged.

The third trial also reported a failed A socket census. Its sample began
at y = 130, excluding the brine tip at y = 129. This was useful visual
evidence only. A later successful trial must establish installation.

## 22:40 · moved display, two workers

Repeated both headless commands above, then appended `-- --shifted`
to the Godot command. The second run uses offset (−1037,19) and two workers
on the same World size. All seven sets of lens and driver masks agreed
with the first run. The transient during ADD to SUB was absent. The
northwest lead and lens changed at 116 / 119 ticks on XOR, 104 / 199 on
return to ADD, 2 / 5 on removing the link and 2 / 85 on repair. This
changes placement and worker count together. It shows why only the
settled levels, not an individual transient duration, are reusable.

## 22:41 · fourth Vulkan inspection

The fourth integrated Workbench run recorded 51 checks with no failures.
Its 1600 × 900 `03-decoder.png` at tick 429, SHA-256
`ac7d3c82e614f03d5648be04901ca6c98301f735992bf14747b10c79f9417c8c`,
showed readable ADD, SUB, XOR and XNOR labels, the plus sign and a dark
C8 lens. Compared with the earlier run the small pale-steel captions
on the amber panel remained legible. Parts of the neon title dimmed in
the tick 450 overview. The [relief shader](../../../godot/shaders/material_relief.compute.txt#L405)
deliberately flickers groups of sign tiles. This effect can change a
static legend without any input change. The 25 live pixels use Signal
Lamp 231 rather than those neon IDs.

## 22:43–22:47 · actual Workbench pad operation

Recovered checkpoint `7e526015bd6e8cf2abb11d003ce22d869e2ac9ae` plus the
local Foundry revisions. On the same Godot and native Windows versions
as above, the [gesture fixture](../../../godot/tests/test_foundry_controls.gd)
loaded the complete map. The final headless run used the following on-disk
SHA-256 values.

| Input | SHA-256 |
|---|---|
| `godot/data/exemplar_maps/foundry.json` | `de26c00fca2a4519d0ce5d2def8d809d01223b441d040cebc29c41a0a8e72933` |
| `godot/data/exemplar_maps/foundry.play` | `70eeef9c2b91bb6e59fa48c5601fa6633fd2468965416041de48c0fd46f06200` |
| `godot/tests/test_foundry_controls.gd` | `7b676acd92d7174e8319292ae591c6e03e7e28aa98c1fd9eca1627f6a333ee40` |

Run from the repository root with a fresh Workbench profile. Allow 120
seconds. This uses the ordinary simulation worker selection, the map's
default Wave Flow and a 1600 × 900 headless viewport. It does not perform
a GPU check.

```powershell
$env:CYBERSAND_SOURCE_REVISION = git rev-parse HEAD
& 'C:\Godot47\Godot_v4.7-stable_win64_console.exe' --headless --path godot --script res://tests/test_foundry_controls.gd
```

**Working gesture.** In **Paint & save** keep the cursor on **Paint** and
the active layer on **Play**. The fresh map had Brush, radius 2, and Sand
selected. Select **Brine · 24** in Material. While paused, **E** selects
Eraser, **B** restores Brush, and **[** and **]** adjust radius. Move focus
out of text entry before using keys. Wheel up over B0 three times to
reach 240 × 135 cells on the default camera. Three more **Shift + wheel**
increments reached 123 × 69. Fine zoom makes a one-cell aiming error
easier to spot. Middle drag pans. Check the cell coordinates in the status
line. Left-click (214,131) once. Right-click the same point to clear.
Wait for each brush edit to finish before resuming with **P**.

**Failed assumption.** Two initial attempts to fill B0 while running
left it dry, including one after 24 ticks. The
[live brush](../../../godot/scripts/shared_workbench.gd#L2999) excludes
[staged Brine](../../../godot/scripts/workbench_setup.gd#L158). Paused
Brush gestures go through the
[shape editor](../../../godot/scripts/workbench_paint_editor_controller.gd#L734)
instead. At radius zero, the paused editor read zero while the
[live brush](../../../godot/scripts/shared_workbench.gd#L450) retained
radius two. Always pause for exact pad or one-cell changes. A 13-cell
disc belongs on the socket centre, three rows above its sensing row.

The final `FOUNDRY_CONTROLS` record had 41 checks and zero failures.
Scripted dropdown, key and mouse gestures filled and emptied exactly 13
cells while preserving the five probes. The right-click restored all 81
cells in the sampled socket. At tick 111 the running Brine attempt still
showed zero Brine. A paused refill, **Ctrl+Z** and another refill kept the
tick fixed. At tick 452 the socket retained 13 Brine. The published B0,
lamp and Q0 condition bytes were 255, 87 and 0. A second paused erase and
resume through tick 793 gave zero Brine and bytes 0, 0 and 255. Generation
3 remained installed. The native PAINT sample established material
identity. The [copied Main image](../../../godot/tests/test_foundry_controls.gd#L63)
established the downstream change without accessing mutable World state.

## 22:48 · from the real control panel to the glyph

A diagnostic child of [test_foundry.gd](../../../godot/tests/test_foundry.gd)
used the same Play file, Godot, headless Windows runtime and time allowance.
Use `install(2,true)` for its 1536 × 416 arithmetic crop with default liquid
policy. For each mode in `[0,1,3,2,0]`, call `set_inputs(93,78,mode)`,
advance 400 ticks and read the four lenses and 25 lead/lens pairs from the
[display fixture](../../../godot/tests/foundry_display.gd#L25). This time
the signals entered at (72,151) and (116,167). They traversed all eight
slices. Measured lens masks were 1, 2, 8, 4, 1. Every row matched the
glyphs above at that sample. It does not establish 400 ticks as a minimum
or guarantee that downstream plant decisions have settled by then.
